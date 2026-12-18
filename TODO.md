# TODO

Potential future optimizations for the image builds.

## Strip job tooling out of the controller image

The controller (`Dockerfile`) should only run Jenkins itself, not jobs. Running jobs on the built-in node is discouraged, and nothing currently runs there. Everything a job needs belongs only in `Dockerfile.agent`.

* Remove the docker CLI, GitHub CLI, rush and regctl from `Dockerfile`
* Trim the apt package list down to what the controller needs (e.g. `parallel`, `jq`, `xmlstarlet`, `lynx`, `w3m` are likely job tools)
* Decide whether the controller still needs the `docker`/`docker2` groups and passwordless sudo
* Check whether `discord_notify.sh` is ever called from the controller (e.g. in a `post` block running on the built-in node) before removing it
* Set the built-in node's executors to `0` so nothing can be scheduled there
* Drop the matching `--build-arg`s for the controller build in `Jenkinsfile.jenkins` (`jenkinsfiles` repo)

## Consolidate apt-get steps

Each extra `apt-get update` re-downloads and re-parses the full Debian index. Add the Docker and GitHub CLI repos/keys first, then do a single `apt-get update` and `apt-get install`. Little caching is lost: the docker/gh layers already rebuild whenever `JENKINS_VER` or the base image changes (`--pull`), because they come after the Jenkins install.

## Route HTTPS apt repos through apt-cacher-ng

`download.docker.com` and `cli.github.com` are `https://` sources, so they probably skip apt-cacher-ng (only `http://` follows `http_proxy`). Set up a remap in the acng config so those repos are cached too, rather than putting the `http://HTTPS///` URL form into the Dockerfile.

## Pin unpinned tools

* **helm**: currently installed by piping `get-helm-4` from helm's `main` branch into `bash`. The cached layer keeps an old helm until something earlier changes. Add a `HELM_VER` arg and download the release tarball directly.
* **gh** and **docker-ce-cli**: no version arg, so they only update when an earlier layer rebuilds. Less of a concern since the base image changes regularly.

## Use `ADD --link` / `COPY --link` for standalone binaries

A cache miss breaks the cache for every following step. `--link` layers don't depend on the layers below them, so they stay cached across Jenkins version and base image changes. They also keep identical blobs, so the push can skip them.

* Single-file downloads (regctl, yq, buildx): `ADD --link --chmod=755 <url> <dest>`
* Tarballs (rush, helm): download/extract in a separate stage, then `COPY --link --from=<stage>`
* Use `TARGETARCH` instead of `$(dpkg --print-architecture)` / hardcoded `amd64`
* Add `# syntax=docker/dockerfile:1` at the top (`--link` needs dockerfile syntax 1.4+)
* Optionally add `--checksum=` to `ADD`

## Shared base stage

If the controller keeps any shared setup, a single Dockerfile with a common `base` stage and `--target controller` / `--target agent` lets BuildKit build the shared parts once on the same builder. This needs Jenkinsfile and cache-ref changes. Stripping the controller (above) makes this less worthwhile.
