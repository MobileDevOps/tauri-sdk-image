#!/bin/bash
# Runs inside the image: checks the tools, creates new Tauri apps with create-tauri-app and
# builds them with tauri-build.
set -euo pipefail

CREATE_TAURI_APP_VERSION="4.7.5"

uname -m
java -version
rustc --version | grep "rustc $RUST_VERSION "
cargo --version
rustup target list --installed | tee /tmp/targets.txt
for target in aarch64-linux-android armv7-linux-androideabi i686-linux-android x86_64-linux-android; do
  grep -qx "$target" /tmp/targets.txt
done
cargo tauri --version | grep -x "tauri-cli $TAURI_CLI_VERSION"
grep "Pkg.Revision = $NDK_VERSION" "$NDK_HOME/source.properties"
node --version
npm --version
yarn --version
pnpm --version

# The Cargo registry must not be part of the image
if [ -d "$CARGO_HOME/registry" ]; then
  echo "The image contains the Cargo registry" >&2
  exit 1
fi

apksigner="$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -1)"
keytool -genkeypair -noprompt -keystore /tmp/release.keystore -alias upload -keyalg RSA -keysize 2048 \
  -validity 1 -dname "CN=tauri-sdk-image test" -storepass test-store-pass -keypass test-store-pass
# JKS key stores can have another password for the key
keytool -genkeypair -noprompt -storetype JKS -keystore /tmp/release.jks -alias upload -keyalg RSA -keysize 2048 \
  -validity 1 -dname "CN=tauri-sdk-image jks" -storepass test-store-pass -keypass test-key-pass 2> /dev/null

# --- A new app with npm, the same way as in the README ----------------------------------

cd "$HOME/app"
npx --yes "create-tauri-app@$CREATE_TAURI_APP_VERSION" sample --template vanilla --manager npm \
  --identifier net.mobiledevops.sample --yes
cd sample

# Signed release build for all architectures, with the key store from a CI secret. The
# frontend build saves its environment, which must not contain the signing settings.
ANDROID_KEYSTORE_BASE64="$(base64 -w0 /tmp/release.keystore)" ANDROID_KEYSTORE_PASSWORD=test-store-pass \
  ANDROID_KEY_ALIAS=upload tauri-build -- --config '{"build":{"beforeBuildCommand":"env > /tmp/build-env.txt"}}' \
  2>&1 | tee /tmp/build.log
out="src-tauri/gen/android/app/build/outputs"
apk="$out/apk/universal/release/app-universal-release-signed.apk"
aab="$out/bundle/universalRelease/app-universal-release.aab"
grep -q "Creating the Android project" /tmp/build.log
grep -q "with npx --no -- tauri" /tmp/build.log
test -s /tmp/build-env.txt
if grep -E "ANDROID_KEY|test-store-pass" /tmp/build-env.txt /tmp/build.log; then
  echo "The build could read the signing settings" >&2
  exit 1
fi

# The APK has to be signed with the key and contain the Rust library for all architectures
"$apksigner" verify --print-certs "$apk" | grep "CN=tauri-sdk-image test"
unzip -l "$apk" > /tmp/apk.txt
grep -q "classes.dex" /tmp/apk.txt
for abi in arm64-v8a armeabi-v7a x86 x86_64; do
  grep -q "lib/$abi/libsample_lib.so" /tmp/apk.txt
done
jarsigner -verify -certs "$aab" | grep -q "jar verified"
keytool -printcert -jarfile "$aab" | grep "CN=tauri-sdk-image test"
unzip -l "$aab" | grep -q "base/lib/arm64-v8a/libsample_lib.so"
# No secret may stay in the project
if find . -path ./node_modules -prune -o \( -name '*.keystore' -o -name '*.jks' -o -name keystore.properties \) -print | grep .; then
  echo "tauri-build left a key store in the project" >&2
  exit 1
fi

# Split APKs, signed with a JKS key store from a file, into an output folder. npm ci
# installs the dependencies from the lock file of the first build. The project belongs to
# another user, like a mounted folder on a Linux host, and has to keep that owner.
chown -R 1000:1000 "$HOME/app/sample"
ANDROID_KEYSTORE_FILE=/tmp/release.jks ANDROID_KEYSTORE_PASSWORD=test-store-pass ANDROID_KEY_ALIAS=upload \
  ANDROID_KEY_PASSWORD=test-key-pass \
  tauri-build --format apk --split-per-abi --target aarch64 --target armv7 --output /tmp/split
"$apksigner" verify --print-certs /tmp/split/app-arm64-release-signed.apk | grep "CN=tauri-sdk-image jks"
"$apksigner" verify /tmp/split/app-arm-release-signed.apk
test "$(find /tmp/split -name '*.apk' | wc -l)" -eq 2
if find "$HOME/app/sample" -user 0 | grep -m 5 .; then
  echo "tauri-build left files of root in the project" >&2
  exit 1
fi

# Release build without a key store: unsigned, with a hint
tauri-build --skip-install --format aab --target x86_64 2>&1 | tee /tmp/unsigned.log
grep -q "didn't sign the release files" /tmp/unsigned.log
test -s "$aab"

# Debug build as APK, from the parent folder with the folder of the app
cd "$HOME/app"
tauri-build --debug --target x86_64 --skip-install --output /tmp/debug sample
"$apksigner" verify /tmp/debug/app-universal-debug.apk
if ls /tmp/debug/*.aab > /dev/null 2>&1; then
  echo "tauri-build --debug created an .aab file" >&2
  exit 1
fi

# --- New apps with pnpm and Yarn ---------------------------------------------------------

# Both share the compiled Rust dependencies
export CARGO_TARGET_DIR=/tmp/target-js
for manager in pnpm yarn; do
  npx --yes "create-tauri-app@$CREATE_TAURI_APP_VERSION" "$manager-sample" --template vanilla --manager "$manager" \
    --identifier "net.mobiledevops.$manager" --yes
  # The lock file selects the package manager
  (cd "$manager-sample" && "$manager" install)
  tauri-build --debug --target aarch64 "$manager-sample" 2>&1 | tee "/tmp/$manager.log"
  grep -q "Installing dependencies with $manager" "/tmp/$manager.log"
  grep -qE "with (pnpm exec|yarn) tauri" "/tmp/$manager.log"
  test -s "$manager-sample/src-tauri/gen/android/app/build/outputs/apk/universal/debug/app-universal-debug.apk"
done
unset CARGO_TARGET_DIR

# --- A new app without JavaScript, built with cargo tauri of the image ------------------

npx --yes "create-tauri-app@$CREATE_TAURI_APP_VERSION" rust-only --template vanilla --manager cargo \
  --identifier net.mobiledevops.rustonly --yes
tauri-build --debug --target aarch64 rust-only 2>&1 | tee /tmp/cargo.log
grep -q "with cargo tauri" /tmp/cargo.log
test -s rust-only/src-tauri/gen/android/app/build/outputs/apk/universal/debug/app-universal-debug.apk

# --- Wrong input has to fail with a clear message ----------------------------------------

expect_error() {
  local message="$1"
  shift
  if "$@" > /tmp/wrong.log 2>&1; then
    echo "Expected an error for: $*" >&2
    exit 1
  fi
  grep -q "$message" /tmp/wrong.log || { cat /tmp/wrong.log >&2; exit 1; }
}
mkdir -p /tmp/empty
expect_error "No Tauri project" tauri-build /tmp/empty
expect_error "Found more than one Tauri project" tauri-build "$HOME/app"
expect_error "Unknown format: zip" tauri-build --format zip sample
expect_error "Unknown target: arm64" tauri-build --target arm64 sample
expect_error "Can't open the key" env ANDROID_KEYSTORE_FILE=/tmp/release.keystore \
  ANDROID_KEYSTORE_PASSWORD=wrong-pass ANDROID_KEY_ALIAS=upload tauri-build --skip-install sample
expect_error "ANDROID_KEY_ALIAS is not set" env ANDROID_KEYSTORE_FILE=/tmp/release.keystore \
  ANDROID_KEYSTORE_PASSWORD=test-store-pass tauri-build --skip-install sample
expect_error "Can't open the key" env ANDROID_KEYSTORE_FILE=/tmp/release.jks ANDROID_KEYSTORE_PASSWORD=test-store-pass \
  ANDROID_KEY_ALIAS=upload ANDROID_KEY_PASSWORD=wrong-pass tauri-build --skip-install sample
# A missing key store secret must not create unsigned files
expect_error "ANDROID_KEYSTORE_BASE64 or ANDROID_KEYSTORE_FILE is not set" env ANDROID_KEYSTORE_BASE64= \
  ANDROID_KEYSTORE_PASSWORD=test-store-pass ANDROID_KEY_ALIAS=upload tauri-build --skip-install sample
expect_error "is not valid base64" env ANDROID_KEYSTORE_BASE64="not base64!" ANDROID_KEYSTORE_PASSWORD=test-store-pass \
  ANDROID_KEY_ALIAS=upload tauri-build --skip-install sample

# Bun projects need --skip-install
mkdir -p /tmp/bun/src-tauri
cp sample/package.json /tmp/bun/
touch /tmp/bun/bun.lock
cp sample/src-tauri/tauri.conf.json sample/src-tauri/Cargo.toml /tmp/bun/src-tauri/
expect_error "Bun is not part of the image" tauri-build /tmp/bun
# With --skip-install, the next check after the package manager stops it
expect_error "ANDROID_KEYSTORE_BASE64 or ANDROID_KEYSTORE_FILE is not set" env ANDROID_KEY_ALIAS=upload \
  tauri-build --skip-install /tmp/bun

mkdir -p /tmp/v1/src-tauri
echo '{}' > /tmp/v1/src-tauri/tauri.conf.json
printf '[package]\nname = "old"\n\n[dependencies]\ntauri = { version = "1.8", features = [] }\n' > /tmp/v1/src-tauri/Cargo.toml
expect_error "uses Tauri 1" tauri-build /tmp/v1
echo "Sample apps built successfully"
