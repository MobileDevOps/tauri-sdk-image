# The base image contains the Android SDK with the platforms 36, 36.1, 37.0 and 37.2, the
# build tools 36.1.0 and 37.0.0, and the JDKs 21 and 25
FROM mobiledevops/android-sdk-image:37.0.0

LABEL maintainer="messeb"
LABEL org.opencontainers.image.source="https://github.com/MobileDevOps/tauri-sdk-image"

# Tauri CLI (cargo tauri), prebuilt by the Tauri team
# https://github.com/tauri-apps/tauri/releases
ENV TAURI_CLI_VERSION="2.13.1"
ENV TAURI_CLI_CHECKSUM_AMD64="a7ce5f42f83c7c6d943b64497969a36d496ca7a10f5be1c4e231e4c29684a245"
ENV TAURI_CLI_CHECKSUM_ARM64="2b90893a29fee1ea98a45220aac18fea5cd3ad3e01250269292942cf86a4e115"

# Rust toolchain, installed with rustup
# https://releases.rs, https://rust-lang.github.io/rustup/
ENV RUST_VERSION="1.101.0"
ENV RUSTUP_VERSION="1.29.4"
ENV RUSTUP_CHECKSUM_AMD64="dd881cd289f588cae10e098b675fe77e2dc66cba7246a2ef2381f33a0f363c13"
ENV RUSTUP_CHECKSUM_ARM64="62688ed6e38d7331725d3d7d6029811188350be85d74f07f6edf22929a8a9125"

# Android NDK, which compiles and links the Rust code of the app. sdkmanager verifies the
# download. Google publishes the stable NDK for Linux on x86_64 only. sdkmanager runs the
# Android CLI, which exists for x86_64 only as well.
# https://developer.android.com/ndk/downloads
ENV NDK_VERSION="30.0.16248370"

# https://nodejs.org/dist/
ENV NODE_VERSION="26.15.1"
ENV NODE_CHECKSUM_AMD64="1866b4e5a0116e006cdffd40c32980429760613406df18fa5e8900efd0a662cd"
ENV NODE_CHECKSUM_ARM64="445cbe20f8dd106dabd470c81bcb0f7758684dac81dc2b68dffcb8af6de927b5"

# Corepack provides Yarn and pnpm in the version of the "packageManager" field of the app.
# It must not ask before a download and not add the field to the package.json of the app.
ENV COREPACK_VERSION="0.37.0"
ENV COREPACK_ENABLE_DOWNLOAD_PROMPT="0"
ENV COREPACK_ENABLE_AUTO_PIN="0"

# Rust is outside of $HOME: GitHub Actions sets another HOME in job containers. The rustup
# toolchain comes before the older Rust of Ubuntu in the base image.
ENV RUSTUP_HOME="/usr/local/rustup"
ENV CARGO_HOME="/usr/local/cargo"
ENV PATH="$CARGO_HOME/bin:$PATH"
ENV NDK_HOME="$ANDROID_HOME/ndk/$NDK_VERSION"
ENV ANDROID_NDK_HOME="$NDK_HOME"

# Install Rust with the standard libraries for the four Android architectures. The path
# check would only warn about the Rust of Ubuntu, and HOME about the home folder of root.
RUN case "$(dpkg --print-architecture)" in \
    amd64) RUST_ARCH="x86_64"; RUSTUP_CHECKSUM="$RUSTUP_CHECKSUM_AMD64" ;; \
    arm64) RUST_ARCH="aarch64"; RUSTUP_CHECKSUM="$RUSTUP_CHECKSUM_ARM64" ;; \
    *) echo "Unsupported architecture"; exit 1 ;; \
    esac \
    && curl -fsSL "https://static.rust-lang.org/rustup/archive/$RUSTUP_VERSION/$RUST_ARCH-unknown-linux-gnu/rustup-init" > /tmp/rustup-init \
    && echo "$RUSTUP_CHECKSUM /tmp/rustup-init" | sha256sum -c \
    && chmod +x /tmp/rustup-init \
    && HOME=/root RUSTUP_INIT_SKIP_PATH_CHECK=yes /tmp/rustup-init -y -q --no-modify-path --profile minimal --default-toolchain "$RUST_VERSION" \
    && rm /tmp/rustup-init \
    && rustup target add aarch64-linux-android armv7-linux-androideabi i686-linux-android x86_64-linux-android \
    && rustup set auto-self-update disable \
    && rm -rf "$CARGO_HOME/registry" "$RUSTUP_HOME/downloads" "$RUSTUP_HOME/tmp" \
    && chmod -R a+w "$RUSTUP_HOME" "$CARGO_HOME" \
    && rustc --version

# Install the NDK without the debugger (LLDB), the profiler (simpleperf) and the musl host
# toolchain, which builds don't need. Add the default build tools of the Android Gradle
# Plugin of new Tauri apps, so that builds don't download them.
RUN sdkmanager "ndk;$NDK_VERSION" "build-tools;36.0.0" > /dev/null \
    && cd "$NDK_HOME" \
    && rm -rf simpleperf toolchains/llvm/prebuilt/linux-x86_64/musl toolchains/llvm/prebuilt/linux-x86_64/python3 \
       toolchains/llvm/prebuilt/linux-x86_64/bin/lldb* toolchains/llvm/prebuilt/linux-x86_64/lib/liblldb* \
    && test -x "$NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/clang"

# Install Node.js with npm
RUN case "$(dpkg --print-architecture)" in \
    amd64) NODE_ARCH="x64"; NODE_CHECKSUM="$NODE_CHECKSUM_AMD64" ;; \
    arm64) NODE_ARCH="arm64"; NODE_CHECKSUM="$NODE_CHECKSUM_ARM64" ;; \
    *) echo "Unsupported architecture"; exit 1 ;; \
    esac \
    && curl -fsSL "https://nodejs.org/dist/v$NODE_VERSION/node-v$NODE_VERSION-linux-$NODE_ARCH.tar.gz" > /tmp/node.tar.gz \
    && echo "$NODE_CHECKSUM /tmp/node.tar.gz" | sha256sum -c \
    && tar -xzf /tmp/node.tar.gz -C /usr/local --strip-components=1 --no-same-owner \
       --exclude="*/CHANGELOG.md" --exclude="*/LICENSE" --exclude="*/README.md" \
    && rm /tmp/node.tar.gz \
    && npm install --global "corepack@$COREPACK_VERSION" \
    && corepack enable \
    && npm cache clean --force \
    && node --version

# Install the Tauri CLI as cargo-tauri, so that "cargo tauri" works
RUN case "$(dpkg --print-architecture)" in \
    amd64) RUST_ARCH="x86_64"; TAURI_CLI_CHECKSUM="$TAURI_CLI_CHECKSUM_AMD64" ;; \
    arm64) RUST_ARCH="aarch64"; TAURI_CLI_CHECKSUM="$TAURI_CLI_CHECKSUM_ARM64" ;; \
    *) echo "Unsupported architecture"; exit 1 ;; \
    esac \
    && curl -fsSL "https://github.com/tauri-apps/tauri/releases/download/tauri-cli-v$TAURI_CLI_VERSION/cargo-tauri-$RUST_ARCH-unknown-linux-gnu.tgz" > /tmp/tauri.tgz \
    && echo "$TAURI_CLI_CHECKSUM /tmp/tauri.tgz" | sha256sum -c \
    && tar -xzf /tmp/tauri.tgz -C /usr/local/bin --no-same-owner cargo-tauri \
    && rm /tmp/tauri.tgz \
    && cargo tauri --version

# Builds the Android app of the Tauri project, see tauri-build --help
COPY --chmod=755 bin/tauri-build /usr/local/bin/tauri-build
