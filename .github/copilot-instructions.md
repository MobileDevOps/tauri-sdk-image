# Copilot Instructions

## Project Overview

Docker image to build the Android apps of Tauri 2 projects, published as `mobiledevops/tauri-sdk-image` on Docker Hub. It is based on `mobiledevops/android-sdk-image` and adds Rust with the four Android targets, the Android NDK, Node.js and the Tauri CLI. `capacitor-sdk-image`, `react-native-sdk-image`, `maui-sdk-image` and `vega-sdk-image` are sibling projects with the same structure.

The image contains the command `tauri-build` (source: `bin/tauri-build`). It finds the Tauri project, installs the JavaScript dependencies, runs `tauri android init` if `src-tauri/gen/android` is missing, runs `tauri android build` and signs the release files with the key store from environment variables.

## Conventions

- The image is for `linux/amd64` and `linux/arm64`. Google publishes the stable NDK for Linux on x86_64 only, so arm64 hosts run its compiler and linker with x86_64 emulation (the arm64 CI jobs install it with `tonistiigi/binfmt`). `sdkmanager` of the base image runs the Android CLI, which exists for x86_64 only, so the arm64 build needs the emulation too (the release workflow sets up QEMU on the arm64 runner). Keep everything else native.
- Pin every version. Verify downloads with a checksum; sdkmanager verifies the NDK.
- Rust is in `/usr/local/rustup` and `/usr/local/cargo`, not in `$HOME`: GitHub Actions sets another `HOME` in job containers. The Cargo registry must not stay in an image layer.
- `tauri-build` prefers the Tauri CLI of the project (`@tauri-apps/cli` in `node_modules`) and falls back to `cargo tauri` of the image.
- `tauri-build` never writes secrets into the project. The key store from `ANDROID_KEYSTORE_BASE64` goes into a temporary folder that is deleted at the end.
- `tauri-build` has to work with npm, Yarn, pnpm and Cargo-only projects.

## Testing

- `make lint` runs ShellCheck on the shell scripts
- `make test` builds the image, creates sample apps with `create-tauri-app` and builds them

## Important Context

- The Git tag of a release has to be the Tauri CLI version (`TAURI_CLI_VERSION`). The release workflow checks it.
- The version numbers are repeated in `README.md`.
- The Android SDK and the NDK are licensed by Google, not under the MIT license of this repository.
