# syntax=docker/dockerfile:1
# rebased/repackaged base image that only updates existing packages
FROM mbentley/debian:trixie
LABEL maintainer="Matt Bentley <mbentley@mbentley.net>"

ARG DEBIAN_FRONTEND=noninteractive

# install the jenkins runtime and create the jenkins user; the controller only runs jenkins itself (executors are set to
#   0), so job tooling lives in Dockerfile.agent
#   git (and openssh-client for ssh remotes) is still needed on the controller for SCM polling and lightweight checkout of Jenkinsfiles
RUN apt-get update &&\
  apt-get install --no-install-recommends -y ca-certificates curl fontconfig git-core less libharfbuzz0b openjdk-25-jre-headless openssh-client procps tini &&\
  mkdir -p /var/lib/jenkins/plugins &&\
  chown -R 510:510 /var/lib/jenkins &&\
  groupadd -g 510 jenkins &&\
  useradd -u 510 -g 510 -d /var/lib/jenkins jenkins &&\
  rm -rf /var/lib/apt/lists/*

# standalone files; --link layers don't depend on the layers below them, so they stay cached (and the push can skip
#   them) when the layers above change

# jenkins war (the specified LTS version if JENKINS_VER is set, otherwise the latest LTS); 755 since --chmod also
#   applies to the /usr/share/java directory that ADD creates
ARG JENKINS_VER
ADD --link --chmod=755 "https://get.jenkins.io/war-stable/${JENKINS_VER:-latest}/jenkins.war" /usr/share/java/jenkins.war

# copy in entrypoint
COPY --link entrypoint.sh /entrypoint.sh

# drop from root to jenkins
USER jenkins

# JAVA_OPTS best practices come from https://support.cloudbees.com/hc/en-us/articles/222446987-Prepare-Jenkins-for-Support
ENV LANG=C.UTF-8 \
  JENKINS_HOME=/var/lib/jenkins \
  JAVA_OPTS="-XX:+UseG1GC -XX:MaxRAMPercentage=50.0 -XX:InitialRAMPercentage=25.0 -XX:+DisableExplicitGC -Dorg.jenkinsci.plugins.pipeline.modeldefinition.parser.RuntimeASTTransformer.SCRIPT_SPLITTING_TRANSFORMATION=true"

VOLUME /var/lib/jenkins
EXPOSE 8080
ENTRYPOINT ["/entrypoint.sh"]
CMD ["jenkins"]
