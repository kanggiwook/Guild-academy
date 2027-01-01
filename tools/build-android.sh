#!/usr/bin/env bash
# Build a sideloadable test APK with the local Godot release template.
# Prerequisites: matching Godot 4.7.2 export templates, Java with keytool,
# Android SDK Build Tools 35+, platform-tools, OpenSSL, unzip and tar.
# Usage: ANDROID_HOME=/path/to/sdk tools/build-android.sh [output.apk]
set -euo pipefail
umask 077
root=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-"$root/godot/build/GuildAcademy.apk"}
sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}}
if [[ ! -d "$sdk/build-tools" ]]; then
    echo "Set ANDROID_HOME to the Android SDK directory." >&2
    exit 1
fi
bt=${ANDROID_BUILD_TOOLS:-$(find "$sdk/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -n 1)}
java_home=${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}
keys=${XDG_DATA_HOME:-"$HOME/.local/share"}/guild-academy/test-signing
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$keys" "$work/game" "$work/config/godot" "$work/cache" "$(dirname "$out")"
# Reuse a private test identity so a later build can update the same installation.
if [[ ! -f "$keys/test.p12" ]]; then
    openssl rand -hex 32 > "$keys/test.pass"
    "$java_home/bin/keytool" -genkeypair -storetype PKCS12 -keyalg RSA -keysize 3072 \
        -keystore "$keys/test.p12" -storepass:file "$keys/test.pass" -alias guildacademy \
        -validity 10000 -dname "CN=Guild Academy Test"
fi
export XDG_CONFIG_HOME="$work/config" XDG_CACHE_HOME="$work/cache"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" <<SETTINGS
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$java_home"
export/android/android_sdk_path = "$sdk"
export/android/shutdown_adb_on_exit = false
SETTINGS
# Isolate the import cache, omit local editor secrets, and sign only after
# zipalign. The source preset stays signed for normal Android editor exports.
tar -C "$root/godot" --exclude='./.godot' --exclude='./build' --exclude='./tests' \
    --exclude='*.keystore' --exclude='*.p12' --exclude='*.jks' -cf - . | tar -C "$work/game" -xf -
sed -i 's/^package\/signed=true$/package\/signed=false/' "$work/game/export_presets.cfg"
engine=("${GODOT:-godot}" --headless --audio-driver Dummy --path "$work/game")
"${engine[@]}" --import 2>&1 | tee "$work/import.log"
if grep -qE '^(SCRIPT )?ERROR:' "$work/import.log"; then exit 1; fi
"${engine[@]}" --export-release Android "$work/app.apk" 2>&1 | tee "$work/export.log"
if grep -qE '^(SCRIPT )?ERROR:' "$work/export.log"; then exit 1; fi
"$bt/zipalign" -P 16 -f 4 "$work/app.apk" "$work/aligned.apk"
"$bt/apksigner" sign --ks "$keys/test.p12" --ks-key-alias guildacademy \
    --ks-pass "file:$keys/test.pass" --v4-signing-enabled false \
    --out "$work/test.apk" "$work/aligned.apk"
"$bt/apksigner" verify --verbose --print-certs "$work/test.apk"
"$bt/zipalign" -P 16 -c 4 "$work/test.apk"
unzip -tq "$work/test.apk"
"$bt/aapt" dump badging "$work/test.apk" | grep -E '^(package:|sdkVersion:|targetSdkVersion:|native-code:|launchable-activity:)'
install -m 0644 "$work/test.apk" "$out"
sha256sum "$out"
