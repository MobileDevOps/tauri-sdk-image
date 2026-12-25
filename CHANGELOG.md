# Changelog

All notable changes to this project will be documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/). The versions follow the version of the Tauri CLI in the image.

## [Unreleased]

## [2.13.1] - 2026-12-25

### Added

- Image for `linux/amd64` and `linux/arm64`, tags `latest`, `2` and `2.13.1`
- Based on `mobiledevops/android-sdk-image:37.0.0` with the Android SDK platforms 36 to 37.2, the build tools 36.1.0 and 37.0.0, and the JDKs 25 (`JAVA_HOME`) and 21
- Tauri CLI 2.13.1 as `cargo tauri`
- Rust 1.101.0 with rustup 1.29.4 and the targets `aarch64-linux-android`, `armv7-linux-androideabi`, `i686-linux-android` and `x86_64-linux-android`
- Android NDK r30 (30.0.16248370) without LLDB and simpleperf, and the build tools 36.0.0
- Node.js 26.15.1 with npm, and Yarn and pnpm via Corepack 0.37.0
- `tauri-build` command that finds the Tauri project, installs the JavaScript dependencies, creates the Android project if needed, builds the `.apk` and `.aab` files and signs them with the key store from environment variables

[Unreleased]: https://github.com/MobileDevOps/tauri-sdk-image/compare/2.13.1...HEAD
[2.13.1]: https://github.com/MobileDevOps/tauri-sdk-image/releases/tag/2.13.1
