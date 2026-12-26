# SHADOW STRIKE: APOCALYPSE — Build & Verification Instructions

## Project Summary
- **Engine:** Godot 4.3 stable (`GL Compatibility` renderer)
- **Language:** GDScript
- **Target:** Android ARM64-v8a (Min SDK 31 / Android 12, Target SDK 35 / Android 15–16 compatible)
- **Orientation:** Sensor Landscape (`1280x720` base, `canvas_items` + `expand`)
- **Package ID:** `com.shadowstrike.apocalypse`
- **Offline:** Zero internet, ad, analytics, or account permissions (`permissions/internet=false`)
- **Campaign:** 10 handcrafted stages, 8 upgradeable weapons (Lv1–Lv3), 6 enemy archetypes + mini-bosses, 10 unique multi-phase bosses, 14 offline achievements, local JSON save system, synthesized music & SFX, multi-touch mobile controls with adjustable scale/opacity/position.

## Why the APK Was Not Compiled Inside This Termux Sandbox
The current Termux/Android environment lacks:
1. **Godot 4.3 headless editor binary** (not shipped in Termux `apt` repos; official releases require glibc Linux/macOS/Windows).
2. **Godot 4.3 Android Export Templates** (~1 GB prebuilt `android_release.apk` / `android_debug.apk`).
3. **OpenJDK 17 (`java`, `javac`, `keytool`)** — available via `pkg` but not installed.
4. **Android SDK** (`sdkmanager`, `platform-tools`, `build-tools`, `platforms/android-35`, `apksigner`, `zipalign`) — Google only distributes x86_64 binaries.

## Option 1 — Automatic Cloud Build via GitHub Actions (Recommended)
1. Create a new GitHub repository and upload/push this project folder.
2. GitHub Actions automatically runs `.github/workflows/build-android-apk.yml`.
3. Download the signed ARM64-v8a APK from **Actions → Artifacts → `SHADOW_STRIKE_APOCALYPSE-arm64-apk`**.

## Option 2 — Local Build on PC (Linux / macOS / WSL2)
Prerequisites:
- Godot 4.3 stable + matching Export Templates (`Editor → Manage Export Templates`)
- OpenJDK 17 (`JAVA_HOME` configured)
- Android SDK with `platform-tools`, `platforms;android-35`, `build-tools;35.0.0` (`ANDROID_HOME` configured)

Build command:
```bash
chmod +x tools/build_apk.sh
./tools/build_apk.sh
```
Output: `build/SHADOW_STRIKE_APOCALYPSE.apk`

## Option 3 — Export Directly From Godot 4.3 GUI
1. Open `project.godot` in Godot 4.3.
2. Wait for automatic asset import (~5 seconds).
3. Go to **Project → Export → Android**.
4. Configure your release keystore path/alias/password (or run `keytool` as shown in `tools/build_apk.sh`).
5. Click **Export Project...** → save as `SHADOW_STRIKE_APOCALYPSE.apk`.

## Installing & Verifying on Android 12–16
```bash
adb install -r build/SHADOW_STRIKE_APOCALYPSE.apk
unzip -l build/SHADOW_STRIKE_APOCALYPSE.apk | grep "lib/"   # confirms arm64-v8a only
apksigner verify --verbose build/SHADOW_STRIKE_APOCALYPSE.apk
```
