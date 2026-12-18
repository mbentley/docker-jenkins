# syntax=docker/dockerfile:1
# rebased/repackaged base image that only updates existing packages
FROM mbentley/debian:trixie
LABEL maintainer="Matt Bentley <mbentley@mbentley.net>"

ARG JENKINS_VER
ARG DEBIAN_FRONTEND=noninteractive

# jenkins apt repo signing key (ascii armored; apt reads .asc keys directly so gnupg isn't needed)
ADD --link --chmod=644 https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key /etc/apt/keyrings/jenkins.asc

# install jenkins; the controller only runs jenkins itself (executors are set to 0), so job tooling lives in Dockerfile.agent
#   git (and openssh-client for ssh remotes) is still needed on the controller for SCM polling and lightweight checkout of Jenkinsfiles
#   ca-certificates is installed first since the base image doesn't have it and pkg.jenkins.io redirects to https; the second
#   apt-get update keeps the debian lists from the first one so only the jenkins repo is downloaded
RUN apt-get update &&\
  apt-get install --no-install-recommends -y ca-certificates &&\
  echo "deb [arch=\"$(dpkg --print-architecture)\" signed-by=/etc/apt/keyrings/jenkins.asc] http://pkg.jenkins.io/debian-stable binary/" > /etc/apt/sources.list.d/jenkins.list &&\
  apt-get update &&\
  apt-get install --no-install-recommends -y curl fontconfig git-core jenkins less libharfbuzz0b openjdk-25-jre-headless openssh-client procps tini &&\
  mkdir -p /var/lib/jenkins/plugins &&\
  chown -R 510:510 /var/lib/jenkins &&\
  userdel jenkins &&\
  groupadd -g 510 jenkins &&\
  useradd -u 510 -g 510 -d /var/lib/jenkins jenkins &&\
  rm -rf /var/lib/apt/lists/*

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
