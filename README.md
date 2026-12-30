# ELSAIDY SRO — Android Client

Home for the Godot Android client source, GDScript, scenes, UI, protocol definitions and reproducible export configuration.

## Baseline
- Godot 4.7.2, Android ARM64.
- JSON over WebSocket Secure; PROTO=10.
- Existing test APK v7/v8 are historical release artifacts, not substitutes for editable source.

## Import status
This repository currently contains bootstrap documentation only. The extracted Godot scripts/project files and original project structure have not yet been imported from the VPS/build workspace.

## Build policy
- Build from committed Godot project source.
- Keep signing keys outside Git; use protected Actions secrets or a controlled local signing process.
- Publish unsigned/test builds as workflow artifacts until signing and release promotion are configured.
- Record client/server protocol compatibility for every release.

## Source Import Baseline (2026-12-30)
- Full editable Godot `4.7.2` project imported at repository root (`project.godot`, `export_presets.cfg`, `216` `.gd` scripts, `scenes/`, `addons/`, `data/`, `legal/`, `native/efpnative.android.arm64.so.bin`, `rc_assets/`).
- Export preset: `Android-Elsaidy-Test-v8-Candidate` (`arm64-v8a`, `org.elsaidy.sro.jobsro.test`, `versionCode=8`, `versionName=0.8.0`).
- Build/PCK tools imported under `tools/`. No `.apk`, `.pck`, `.gdc`, `.godot/`, or `.keystore` committed.
- `.github/workflows/android-build.yml` pins Godot `4.7.2-stable`, export templates, Temurin JDK 17, and Android SDK `35` — uploads APK as Workflow Artifact only (no auto Release publish or production deploy).
