#!/usr/bin/env bash
set -euo pipefail

# SHADOW STRIKE: APOCALYPSE — Automated Android ARM64-v8a Release APK Builder
# Requires: Godot 4.3 stable + Export Templates + OpenJDK 17 + Android SDK (API 31-35)

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
KEYSTORE="$PROJECT_DIR/android/release.keystore"
KEY_ALIAS="${KEY_ALIAS:-shadowstrike}"
KEY_PASS="${KEY_PASS:-ShadowStrike2026!}"
GODOT_BIN="${GODOT_BIN:-godot4}"

mkdir -p "$BUILD_DIR" "$PROJECT_DIR/android"

if ! command -v "$GODOT_BIN" >/dev/null 2>&1; then
  if command -v godot >/dev/null 2>&1; then
    GODOT_BIN="godot"
  else
    echo "ERROR: Godot 4.3 binary not found. Set GODOT_BIN=/path/to/godot4"
    exit 1
  fi
fi

if [ ! -f "$KEYSTORE" ]; then
  echo "Generating release keystore at $KEYSTORE ..."
  keytool -genkeypair -v \
    -keystore "$KEYSTORE" \
    -alias "$KEY_ALIAS" \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass "$KEY_PASS" -keypass "$KEY_PASS" \
    -dname "CN=Shadow Strike Studio, OU=Games, O=Shadow Strike, L=Global, S=NA, C=US"
fi

echo "Importing project resources..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import

echo "Exporting signed ARM64-v8a release APK..."
GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE" \
GODOT_ANDROID_KEYSTORE_RELEASE_USER="$KEY_ALIAS" \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$KEY_PASS" \
"$GODOT_BIN" --headless --path "$PROJECT_DIR" \
  --export-release "Android" "$BUILD_DIR/SHADOW_STRIKE_APOCALYPSE.apk"

echo "Built APK: $BUILD_DIR/SHADOW_STRIKE_APOCALYPSE.apk"
if command -v apksigner >/dev/null 2>&1; then
  apksigner verify --verbose "$BUILD_DIR/SHADOW_STRIKE_APOCALYPSE.apk"
fi
if command -v unzip >/dev/null 2>&1; then
  echo "Architectures inside APK:"
  unzip -l "$BUILD_DIR/SHADOW_STRIKE_APOCALYPSE.apk" | grep "lib/" || true
fi
