# Contributing

Thank you for your interest in contributing! Please follow the [code of conduct](CODE_OF_CONDUCT.md).

## Development setup

You need Docker, `make` and [ShellCheck](https://www.shellcheck.net). `make test` builds Rust code for Android several times and takes 20 minutes or more.

1. Fork and clone the repository
2. Create a branch from `master`
3. Check the shell scripts: `make lint`
4. Build the image and the sample apps: `make test`

## Update the versions

1. Set `TAURI_CLI_VERSION` in the [Dockerfile](../Dockerfile) to the newest `tauri-cli v2.x.y` [release](https://github.com/tauri-apps/tauri/releases). Set `TAURI_CLI_CHECKSUM_AMD64` and `TAURI_CLI_CHECKSUM_ARM64` to the digests of `cargo-tauri-x86_64-unknown-linux-gnu.tgz` and `cargo-tauri-aarch64-unknown-linux-gnu.tgz`: `gh release view tauri-cli-v<version> -R tauri-apps/tauri --json assets -q '.assets[] | .name + " " + .digest'`
2. Set `RUST_VERSION` to the newest stable Rust of [releases.rs](https://releases.rs). For a new rustup, set `RUSTUP_VERSION` and the checksums of `https://static.rust-lang.org/rustup/archive/<version>/<arch>-unknown-linux-gnu/rustup-init.sha256`.
3. Set `NDK_VERSION` to the newest stable NDK of `sdkmanager --list | grep "ndk;"`.
4. Set `NODE_VERSION` to the newest LTS version, and the checksums to the `linux-x64.tar.gz` and `linux-arm64.tar.gz` values of `https://nodejs.org/dist/v<version>/SHASUMS256.txt`.
5. Set the version of `create-tauri-app` in [test/run.sh](../test/run.sh) to the newest one of `npm view create-tauri-app version`.
6. Run `make test`.
7. Update the versions in `README.md` and `CHANGELOG.md`.

Dependabot updates the base image and the GitHub Actions.

## Pull requests

- Discuss larger changes in an issue first
- Add your change to `CHANGELOG.md` under `[Unreleased]`
- The shell scripts have to pass `make lint`
- The image has to build and pass `make test`

## Release

Maintainers push a Git tag with the Tauri CLI version, for example `2.13.1`. The release workflow stops if the tag doesn't match the Dockerfile. It builds each architecture on its own runner, without emulation, and publishes the image to Docker Hub with the tags `latest`, `2` and `2.13.1`.
