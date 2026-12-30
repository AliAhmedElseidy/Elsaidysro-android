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
