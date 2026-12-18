# TODO

Potential future optimizations for the image builds.

## Pin unpinned tools

* **gh** and **docker-ce-cli**: no version arg, so they only update when the apt layer rebuilds (`JENKINS_VER` or base image changes). Less of a concern since the base image changes regularly.
* Optionally add `--checksum=` to the `ADD --link` downloads in `Dockerfile.agent`

## Shared base stage

The controller no longer shares much with the agent beyond the base packages and jenkins user, but a single Dockerfile with a common `base` stage and `--target controller` / `--target agent` lets BuildKit build the shared parts once on the same builder. This needs Jenkinsfile and cache-ref changes.
