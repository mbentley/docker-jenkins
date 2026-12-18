# rebased/repackaged base image that only updates existing packages
FROM mbentley/debian:trixie
LABEL maintainer="Matt Bentley <mbentley@mbentley.net>"

ARG JENKINS_VER
ARG DEBIAN_FRONTEND=noninteractive

# install jenkins
RUN apt-get update &&\
  apt-get install --no-install-recommends -y bzip2 ca-certificates curl fontconfig git-core gnupg jq less libharfbuzz0b lynx openjdk-25-jre-headless openssh-client parallel patch psmisc sudo tini w3m wget xmlstarlet &&\
  wget -q -O - "https://pkg.jenkins.io/debian-stable/jenkins.io-2026.key" | gpg --dearmor -o /etc/apt/keyrings/jenkins.gpg &&\
  echo "deb [arch=\"$(dpkg --print-architecture)\" signed-by=/etc/apt/keyrings/jenkins.gpg] http://pkg.jenkins.io/debian-stable binary/" > /etc/apt/sources.list.d/jenkins.list &&\
  apt-get update &&\
  apt-get install --no-install-recommends -y jenkins &&\
  mkdir -p /var/lib/jenkins/plugins &&\
  chown -R 510:510 /var/lib/jenkins &&\
  userdel jenkins &&\
  groupadd -g 510 jenkins &&\
  groupadd -g 998 docker &&\
  groupadd -g 999 docker2 &&\
  useradd -u 510 -g 510 -G docker,docker2 -d /var/lib/jenkins jenkins &&\
  echo 'jenkins            ALL = (ALL) NOPASSWD: ALL' > /etc/sudoers.d/jenkinsnosudo &&\
  chmod 0440 /etc/sudoers.d/jenkinsnosudo &&\
  rm -rf /var/lib/apt/lists/*

# install docker cli from the docker repos
RUN wget -q -O - https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg &&\
  echo "deb [arch=\"$(dpkg --print-architecture)\" signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian $(. /etc/os-release && echo "${VERSION_CODENAME}") stable" > /etc/apt/sources.list.d/docker.list &&\
  apt-get update &&\
  apt-get install -y --no-install-recommends docker-ce-cli &&\
  rm -rf /var/lib/apt/lists/*

# install github cli from the github repos
RUN wget -q -O /etc/apt/keyrings/githubcli-archive-keyring.gpg https://cli.github.com/packages/githubcli-archive-keyring.gpg &&\
  chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg &&\
  echo "deb [arch=\"$(dpkg --print-architecture)\" signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" > /etc/apt/sources.list.d/github-cli.list &&\
  apt-get update &&\
  apt-get install -y --no-install-recommends gh &&\
  rm -rf /var/lib/apt/lists/*

# install rush
ARG RUSH_VER
RUN cd /tmp &&\
  wget -q -O rush_linux_amd64.tar.gz "https://github.com/shenwei356/rush/releases/download/${RUSH_VER}/rush_linux_amd64.tar.gz" &&\
  tar xvf rush_linux_amd64.tar.gz &&\
  rm rush_linux_amd64.tar.gz &&\
  chmod +x rush &&\
  mv rush /usr/local/bin/rush

# install regctl
ARG REGCTL_VER
RUN wget -q -O /usr/local/bin/regctl "https://github.com/regclient/regclient/releases/download/${REGCTL_VER}/regctl-linux-$(dpkg --print-architecture)" &&\
  chmod +x /usr/local/bin/regctl

# copy in entrypoint
COPY entrypoint.sh /entrypoint.sh

# copy in discord_notify.sh script
COPY discord_notify.sh /usr/local/bin/discord_notify.sh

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
