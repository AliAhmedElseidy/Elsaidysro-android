# ELSAIDY SRO — Android Client

Editable Godot `4.7.2` ARM64 client source, GDScript, scenes, UI, protocol definitions, and reproducible export configuration.

## Current Baseline (2026-12-30 — Phase 23)
- Engine: **Godot `4.7.2`**, Android **`arm64-v8a`** only.
- Package / Version: `org.elsaidy.sro.jobsro.test` · **`versionCode=9`** · **`versionName=0.9.0`** (commit `68d7286`: visible PvP HUD/menu + `pvp_window.gd`).
- Protocol: **PROTO=10** JSON `{t, d, q}` over HTTPS REST + WSS `/ws` (`BASE="https://hag.elsaidy.org"`, `P163_HOSTS=["hag.elsaidy.org"]`).
- **Resource loading proof (`CONFIRMED`):** **`0` direct `.pk2` reader references**; mounts **`7` external `GDPC v4` PCKs (`990.30 MiB`)** via `boot.gd`, `content6.gd` (`HTTP 206 Range` + SHA-256), and `early_tree.gd`.
- Native extension: `native/efpnative.android.arm64.so.bin` (pure `.efp` particle mesh simulator; zero networking/crypto).

## Phase 23 Documentation
- [GODOT_RESOURCE_INTEGRATION_STATUS.md](docs/GODOT_RESOURCE_INTEGRATION_STATUS.md)
- [ANDROID_DOWNLOAD_SYSTEM_DESIGN.md](docs/ANDROID_DOWNLOAD_SYSTEM_DESIGN.md)
- [PHASE_HISTORY.md](docs/PHASE_HISTORY.md)
- [NEXT_STEPS.md](docs/NEXT_STEPS.md)
- Full 7-report master index lives in `AliAhmedElseidy/Elsaidysro-server` under `docs/reports/PHASE23_UNIFIED_ASSET_ARCHITECTURE/`.

## Build & Storage Policy
- Never commit `.apk`, `.pck`, `.pk2`, `.gdc`, `.godot/`, or `.keystore` files.
- Keep signing keys in protected GitHub Actions secrets (`ANDROID_KEYSTORE_B64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASS`) or controlled local storage.
- Do not publish a new APK before real-device `SM-A165F` acceptance of `v9`.

## Auto-Publish CI/CD (APK -> hag.elsaidy.org/download)
- Workflow: `.github/workflows/android-build.yml` (`release`, `tag v*`, or `workflow_dispatch` with `publish: true`).
- Builds & verifies signed ARM64 APK (`org.elsaidy.sro.jobsro.test`, `PROTO=10`), uploads via SSH secrets to `/opt/jobsro-release/incoming/`, runs atomic `publish_apk.py`, and verifies live HTTPS SHA-256.
- Required GitHub Secrets (names only): `ANDROID_KEYSTORE_B64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASS`, `DEPLOY_HOST`, `DEPLOY_USER`, `DEPLOY_SSH_KEY` (optional: `DEPLOY_PORT`, `DEPLOY_HOST_KEY`).
- Full guide: `Elsaidysro-releases/APK_AUTO_PUBLISH_GUIDE.md`.

## Master Documentation
- **Repository Responsibility:** Godot `4.7.2` ARM64 Android client source (`org.elsaidy.sro.jobsro.test`, `PROTO=10`), UI/shaders, and GitHub Actions build/auto-publish workflow.
- **Central Master Index:** [PROJECT_MASTER_INDEX.md](https://github.com/AliAhmedElseidy/Elsaidysro-server/blob/main/docs/PROJECT_MASTER_INDEX.md)
