# mbentley/jenkins

docker image for jenkins

To pull this image:
`docker pull mbentley/jenkins`

## Jenkins Controller

Example usage:

```bash
docker run -d \
  --name jenkins \
  -p 8080:8080 \
  -e JAVA_OPTS="-XX:+UseG1GC -XX:MaxRAMPercentage=50.0 -XX:InitialRAMPercentage=25.0 -XX:+DisableExplicitGC -Xlog:gc" \
   mbentley/jenkins
```

The controller image only contains what Jenkins itself needs (plus `git` and `openssh-client` for SCM polling and lightweight checkouts); it is meant to run with `0` executors on the built-in node. Job tooling (docker CLI, buildx, `gh`, `regctl`, `helm`, `yq`, `jq`, etc.) is only in the agent image.

Note: Jenkins runs as the user `jenkins` in the container.  The jenkins user uid & gid are `510` in case a volume is used for the data in `/var/lib/jenkins`.

## Jenkins Agent

Example usage:

```bash
docker run -d \
  --name jenkins-agent \
  -e JENKINS_URL="https://jenkins.example.com/" \
  -e JENKINS_SECRET="myjenkinsnodesecretgoeshere" \
  -e WEBSOCKET=true \
  -e NODE_NAME="agent1" \
  -e MAX_MEMORY="2g" \
  -e JAVA_OPTS="-XX:+UseG1GC -XX:+DisableExplicitGC -Xlog:gc" \
   mbentley/jenkins:agent
```

## Additional Options

* `MAX_MEMORY` - optional fixed heap size (sets `-Xmx` and `-Xms`); if unset on the controller, the heap is sized by `MaxRAMPercentage`/`InitialRAMPercentage` in `JAVA_OPTS` (the agent image defaults to `2g`)
* `CUSTOM_OPTS` - append additional options instead of completely overriding `JAVA_OPTS`
* `TUNNEL` - set the `-tunnel` value for a Jenkins agent if using the TCP port

## Build Arguments

* `JENKINS_VER` - optional Jenkins LTS version to install (e.g. `2.580.3`); when unset, the latest LTS is used
* `APT_REMAP_URL` - agent only; optional base URL of an [apt-cacher-ng](https://www.unix-ag.uni-kl.de/~bloch/acng/) instance with `/docker` -> `https://download.docker.com/linux` and `/github-cli` -> `https://cli.github.com/packages` remaps so the third party apt repos are cached too (e.g. `http://acng.example.com:3142`); the repos are only pointed at it during the build and are set back to the upstream URLs in the image. When unset, the upstream repos are used. If you also pass an `http_proxy` build arg, pass `no_proxy` with the apt-cacher-ng host name too (e.g. `--build-arg no_proxy=acng.example.com`); apt-cacher-ng rejects remap requests sent through it as a proxy with a `403`.

## Why not Alpine?

Alpine-based images were tried and dropped; Debian is a better fit for Jenkins:

* **musl libc is slower for build workloads** - multithreaded native code is noticeably slower than on glibc (e.g. `git repack` ~50% slower, `git grep` ~2x, native memory allocation in the JVM ~50% slower, process spawning for `sh` steps ~60% slower). Preloading mimalloc and installing GNU tools narrows the gap but doesn't close it, since thread creation and process spawning are slower in musl itself.
* **busybox tools behave differently** - `grep`, `find`, `xargs`, `tar`, `gzip`, `ps`, `getopt`, etc. are busybox by default; they are slower (`grep -r` ~8x) and lack GNU options pipelines commonly rely on (`grep -P`, `find -printf`, ...). Replacing them with GNU packages erodes most of the image size advantage.
* **busybox `adduser` only honors one `-G`**, so the jenkins user silently ended up with the wrong primary group and without the `docker` group.
* **the headless OpenJDK package lacks `libfontmanager`**, so the Jenkins controller won't start without the full JRE (which pulls in X11 libraries).
