![Tauri Docker Image: build signed Android apps of Tauri 2 projects with one command](docs/images/social-preview.png)

# Docker image for Tauri

[![Build](https://github.com/MobileDevOps/tauri-sdk-image/actions/workflows/staging.yaml/badge.svg)](https://github.com/MobileDevOps/tauri-sdk-image/actions/workflows/staging.yaml)
[![Docker image version](https://img.shields.io/docker/v/mobiledevops/tauri-sdk-image?sort=semver&label=version)](https://hub.docker.com/r/mobiledevops/tauri-sdk-image/tags)
[![Docker pulls](https://img.shields.io/docker/pulls/mobiledevops/tauri-sdk-image)](https://hub.docker.com/r/mobiledevops/tauri-sdk-image)
[![License: MIT](https://img.shields.io/github/license/MobileDevOps/tauri-sdk-image)](LICENSE)

Build the Android app of your [Tauri 2](https://v2.tauri.app) project in your CI pipeline, without installing Rust, the Android SDK and the NDK. The image contains everything `tauri android build` needs, and creates signed `.apk` and `.aab` files with one command.

It works with every frontend of `create-tauri-app`, with npm, Yarn, pnpm and Cargo-only projects, on `linux/amd64` and `linux/arm64`.

## Quick start

Run this in the root folder of your Tauri app, where `src-tauri` is:

```sh
docker run --rm \
  -v "$PWD:/home/mobiledevops/app" \
  -v /home/mobiledevops/app/node_modules \
  mobiledevops/tauri-sdk-image:2.13.1 \
  tauri-build
```

You get a universal APK and an app bundle for all four Android architectures:

```text
src-tauri/gen/android/app/build/outputs/apk/universal/release/app-universal-release-unsigned.apk
src-tauri/gen/android/app/build/outputs/bundle/universalRelease/app-universal-release.aab
```

Release files have to be signed before Android installs them, see [Sign your release](#sign-your-release). For a quick test on a device, build a debug APK with `tauri-build --debug`.

The second `-v` keeps the `node_modules` folder of the container in a temporary volume. Your own `node_modules` folder doesn't change, because it can contain programs that only run on your operating system.

### You don't have a Tauri app yet?

Create one with `create-tauri-app` in the image:

```sh
docker run --rm -v "$PWD:/home/mobiledevops/app" \
  mobiledevops/tauri-sdk-image:2.13.1 \
  npx --yes create-tauri-app@latest my-app --template vanilla --manager npm --identifier com.example.myapp --yes
```

## Build your app with `tauri-build`

`tauri-build` runs all steps from the source code to the signed files:

1. Finds the Tauri project: `src-tauri/tauri.conf.json` in the current folder or a subfolder
2. Installs the JavaScript dependencies from your lock file with npm, Yarn or pnpm. Projects without `package.json` skip this step.
3. Creates the Android project with `tauri android init`, if `src-tauri/gen/android` doesn't exist yet
4. Runs `tauri android build`, which also runs the `beforeBuildCommand` of your `tauri.conf.json` to build the frontend. It uses the Tauri CLI of your project (`@tauri-apps/cli`), or `cargo tauri` of the image if your project has none.
5. Signs the release files, if you set a key store
6. Lists the created files

| Command | Result |
|---|---|
| `tauri-build` | Release APK and AAB for aarch64, armv7, i686 and x86_64 |
| `tauri-build --format aab` | Release AAB only, for Google Play |
| `tauri-build --debug` | Debug APK, which you can install directly |
| `tauri-build --target aarch64` | Only for 64-bit ARM devices, which builds much faster |

| Option | Description |
|---|---|
| `--format <format>` | `apk`, `aab` or `both`. Default: `both`, for `--debug`: `apk` |
| `--target <arch>` | `aarch64`, `armv7`, `i686` or `x86_64`. Repeat it for more than one architecture. Default: all four |
| `--split-per-abi` | One file per architecture instead of one universal file |
| `--output <folder>` | Copies the files into this folder, for example `--output dist-android` |
| `--skip-install` | Doesn't install the JavaScript dependencies |
| `<folder>` | Folder of the app, if it isn't the current folder, for example `tauri-build apps/mobile` |
| `-- <arguments>` | Passes all further arguments to `tauri android build`, for example `-- --features beta` |

You can also run every step yourself. `cargo`, `rustup`, `cargo tauri`, `node`, `npm`, `yarn`, `pnpm` and `sdkmanager` work as usual in the image.

### Sign your release

Set these environment variables, and `tauri-build` signs the release APK and AAB. You don't have to change your `build.gradle.kts` or create a `keystore.properties` file:

| Variable | Description |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Content of your key store, base64 encoded. Made for CI secrets. |
| `ANDROID_KEYSTORE_FILE` | Path to your key store in the container, instead of `ANDROID_KEYSTORE_BASE64` |
| `ANDROID_KEYSTORE_PASSWORD` | Password of the key store |
| `ANDROID_KEY_ALIAS` | Alias of the key |
| `ANDROID_KEY_PASSWORD` | Password of the key, if it differs from the password of the key store |

`base64 < upload-keystore.jks | tr -d '\n'` prints the value for `ANDROID_KEYSTORE_BASE64`. A wrong password or alias stops the command before the build starts, and so does a password or alias without a key store, for example when a CI secret is missing.

Your secrets stay out of your project and the build:

- `tauri-build` writes the key store into a temporary folder and deletes it at the end.
- It removes the variables from its environment before it installs the dependencies, so that install scripts, your `beforeBuildCommand` and Gradle can't read them. Only `keytool`, `apksigner` and `jarsigner` get the passwords.

Signed APKs end with `-signed.apk`, for example `app-universal-release-signed.apk`. App bundles keep their name.

```sh
docker run --rm \
  -v "$PWD:/home/mobiledevops/app" \
  -v /home/mobiledevops/app/node_modules \
  -e ANDROID_KEYSTORE_BASE64 -e ANDROID_KEYSTORE_PASSWORD -e ANDROID_KEY_ALIAS \
  mobiledevops/tauri-sdk-image:2.13.1 \
  tauri-build
```

Don't have a key store yet? Create one with `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload` and keep it out of your repository. See [Android Code Signing](https://v2.tauri.app/distribute/sign/android/) of Tauri.

## What's inside

| Component | Version |
|---|---|
| Tauri CLI (`cargo tauri`) | 2.13.1 |
| Rust | 1.101.0, with the targets `aarch64-linux-android`, `armv7-linux-androideabi`, `i686-linux-android` and `x86_64-linux-android` |
| rustup | 1.29.4 |
| Android NDK | r30 (30.0.16248370) |
| Android SDK | platforms 36, 36.1, 37.0 and 37.2, build tools 36.0.0, 36.1.0 and 37.0.0 |
| Java | JDK 25 (`JAVA_HOME`) and JDK 21 |
| Node.js | 26.15.1 LTS |
| npm | 11.21.3 |
| Yarn, pnpm | version of your app, via [Corepack](https://github.com/nodejs/corepack) 0.37.0 |
| Base image | [mobiledevops/android-sdk-image:37.0.0](https://hub.docker.com/r/mobiledevops/android-sdk-image), Ubuntu 26.04 LTS |

Rust is in `/usr/local/rustup` and `/usr/local/cargo` (`RUSTUP_HOME`, `CARGO_HOME`). `NDK_HOME` and `ANDROID_NDK_HOME` point to the NDK in `/opt/android-sdk-linux/ndk`. The NDK doesn't contain the debugger LLDB and the profiler simpleperf, which builds don't need.

If your project has a `rust-toolchain.toml` file, rustup downloads that Rust version at the start of the build. Add the Android targets to the file, so that rustup installs them as well.

### Tags

[Image tags](https://hub.docker.com/r/mobiledevops/tauri-sdk-image/tags) follow the version of the Tauri CLI. `2` points to the newest Tauri 2 release, `latest` to the most recent release. Use the full version in your CI, so that a new release doesn't change your build.

## Use it in your CI

The examples build a signed release with the key store from the secrets of your CI.

### GitHub Actions

```yaml
# .github/workflows/build.yaml
name: Build

on: push

jobs:
  build:
    runs-on: ubuntu-latest
    container: mobiledevops/tauri-sdk-image:2.13.1
    steps:
      - uses: actions/checkout@v7
      - run: tauri-build --output dist-android
        env:
          ANDROID_KEYSTORE_BASE64: ${{ secrets.ANDROID_KEYSTORE_BASE64 }}
          ANDROID_KEYSTORE_PASSWORD: ${{ secrets.ANDROID_KEYSTORE_PASSWORD }}
          ANDROID_KEY_ALIAS: ${{ secrets.ANDROID_KEY_ALIAS }}
      - uses: actions/upload-artifact@v7
        with:
          name: android
          path: dist-android
```

[Running jobs in a container](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/run-jobs-in-a-container)

### GitLab CI/CD

```yaml
# .gitlab-ci.yml
image: mobiledevops/tauri-sdk-image:2.13.1

stages:
  - build

android:
  stage: build
  # ANDROID_KEYSTORE_BASE64, ANDROID_KEYSTORE_PASSWORD and ANDROID_KEY_ALIAS are masked CI/CD variables
  script:
    - tauri-build --output dist-android
  artifacts:
    paths:
      - dist-android
```

[Docker executor](https://docs.gitlab.com/runner/executors/docker/)

### CircleCI

```yaml
# .circleci/config.yml
version: 2.1

jobs:
  build:
    docker:
      - image: mobiledevops/tauri-sdk-image:2.13.1
    steps:
      - checkout
      - run:
          name: Tauri Android build
          command: tauri-build --output dist-android
      - store_artifacts:
          path: dist-android

workflows:
  build:
    jobs:
      - build
```

[Docker execution environment](https://circleci.com/docs/guides/execution-managed/using-docker/)

## Make it faster

A build compiles the Rust code once per architecture. Build only the architectures you need, for example `--target aarch64` for test builds: almost all Android devices of the last years are 64-bit ARM.

Every new container downloads the Rust crates, Gradle and the Android libraries again. Keep them between runs:

| Folder | Content |
|---|---|
| `src-tauri/target` | Compiled Rust code. It is in your project folder, so a local run keeps it. |
| `/usr/local/cargo/registry` | Downloaded Rust crates (`$CARGO_HOME/registry`) |
| `/root/.gradle` | Gradle and the Android libraries |

On your machine, keep them in Docker volumes:

```sh
docker run --rm -v "$PWD:/home/mobiledevops/app" \
  -v /home/mobiledevops/app/node_modules \
  -v tauri-cargo:/usr/local/cargo/registry \
  -v tauri-gradle:/root/.gradle \
  mobiledevops/tauri-sdk-image:2.13.1 \
  tauri-build
```

In GitHub Actions, cache the folders with [actions/cache](https://github.com/actions/cache) and the paths `src-tauri/target`, `/usr/local/cargo/registry` and `/root/.gradle`.

## Run it on arm64

The image is available for `linux/amd64` and `linux/arm64`. Docker selects the right one for your machine. Rust compiles natively on arm64.

Google publishes the stable NDK, some Android build tools and `sdkmanager` for Linux on x86_64 only. Tauri uses the compiler and linker of the NDK. The arm64 image contains the libraries for these tools, but your host has to emulate x86_64:

- **Docker Desktop on a Mac:** works by default.
- **Linux on arm64**, for example the `ubuntu-24.04-arm` runners of GitHub: install the emulation once with

  ```sh
  docker run --privileged --rm tonistiigi/binfmt --install amd64
  ```

## Solve common problems

| Message | Solution |
|---|---|
| `No Tauri project in …` | Run `tauri-build` in the folder of your app, or add the folder of the app |
| `Found more than one Tauri project` | Add the folder of the app to build, for example `tauri-build apps/mobile` |
| `The project uses Tauri 1, which can't build Android apps` | [Migrate to Tauri 2](https://v2.tauri.app/start/migrate/from-tauri-1/) |
| `Can't open the key "…" in the key store` | Check `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS`. `keytool -list -keystore upload-keystore.jks` shows the aliases. |
| `npm ci` can only install packages when your `package.json` and `package-lock.json` are in sync | Run `npm install` and commit the changed `package-lock.json` |
| `Exec format error` on arm64 | Your host can't run x86_64 programs. Install the emulation, see [Run it on arm64](#run-it-on-arm64) |

## Development

| Command | Description |
|---|---|
| `make build` | Builds the image |
| `make lint` | Checks the shell scripts with [ShellCheck](https://www.shellcheck.net) |
| `make test` | Builds the image and uses it to create and build [sample apps](test/run.sh) |
| `make run` | Opens a shell in the image |
| `make social-preview` | Renders the [image](docs/images/social-preview.html) at the top of this page with Google Chrome |

Every pull request builds and tests the image on amd64 and arm64. Pushing a Git tag publishes the image to Docker Hub.

Contributions are welcome. Please read the [contributing guide](.github/CONTRIBUTING.md) and the [code of conduct](.github/CODE_OF_CONDUCT.md) first. The [changelog](CHANGELOG.md) lists all changes.

## License

The files in this repository are under the [MIT](LICENSE) license.

The image contains the Android SDK and the Android NDK, which are licensed by Google under the [Android Software Development Kit License Agreement](https://developer.android.com/studio/terms). By using the image, you agree to these terms. Tauri, Rust and Node.js are under their own open source licenses. This project is not affiliated with the Tauri Programme within The Commons Conservancy or with Google. Android is a trademark of Google LLC.
