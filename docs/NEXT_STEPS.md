# Android Client Next Steps

1. **`M1` — Real-device `SM-A165F` test of `v9` (`0.9.0+9`):** Verify login, 5-province `hot-swap`, `move.json` water/ice blocking, PvP Cape window, Market, `friend/block`, `pause/resume`, and FPS/RAM.
2. **`M3` — Incremental download upgrade (zero APK rebuild):** Server-side activation of `e.gz` `4 MiB` block-gzip already supported by `scripts/boot/content6.gd:267` + Cloudflare R2 CDN hosting.
3. **`M4` — Optional `Shell 7` / `v10`:** Add `Verify / Repair Game Files` (full SHA-256 re-check of `user://packs/*.pck`) and on-demand downloads for optional provinces & arena zones (`ctf`, `survival_colosseum`, `sook_ctf`).
4. **CI signing:** Owner adds `ANDROID_KEYSTORE_B64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASS` secrets when ready for signed CI builds.

## Master Sync (2026-12-30)
- Live CDN now serves **`9` packs** (`717.09 MiB` `e.gz`, `manifest.json` SHA-256 `62fcc534...`), including `ctf`, `survival_colosseum`, and `sook_ctf` assets — **zero APK rebuild required** (`v0.9.0+9`).
- Server-side **Hwan / Berserk `1.5×` speed + PvE damage + `hizTazele`** is now LIVE.
- Staging-ready `Batch D` (`elsaidy_s6_p25_hd_icons.pck`, `1,430` `@2x` HD icons, `10.06 MiB` `e.gz`) passed Godot `4.7.2` `10/10` headless mount test.
- Physical `SM-A165F` validation remains **`NOT TESTED`** (no ADB device attached).

## Final Execution Sync (2026-12-30)
- **Live CDN now `10` packs (`727.16 MiB` `e.gz`, `manifest.json` `5a2a6e7f...`)** — Batch D (`1,430` `@2x` HD icons, `574` exact `res://` refs) deployed LIVE (zero APK rebuild).
- **Three-Arena Server Engine LIVE** (`ctf_jangan`, `survival_colosseum`, `sook_ctf`) matching existing `scripts/event_ctf.gd` contract.
- **Physical `SM-A165F` test:** still `NOT TESTED` (no ADB device attached).

## Arena / CTF Scheduler & Wire Contract Sync (2026-12-30)
- Server-side UTC scheduler (`ctf_jangan` `:00–:10`, `sook_ctf` `:30–:40`, `survival_colosseum` `:00–:08`/`:30–:38` UTC) and exact `APK v9` wire contract fixes (`state: "registration"`, `event.queue` `id`/`state`, `event.match` `teams`/`players` arrays, `zone.transfer`/`zone.init` with `ctf_arena` + self entity) are now **LIVE** (`PID 155919`).
- **Zero APK rebuild required** (`v0.9.0+9`, `37494f04...`). Event NPCs confirmed `0` (Events UI window only).
- **Physical `SM-A165F` test:** `NOT TESTED` (no ADB device attached).

## Master Audit P0/P1 & Job Engine Sync (2026-12-30)
- Server-side clean-room **`sistem_job.js`** (`job.register`/`activate`/`cancel`/`leave`/`info`, `caravan.state`/`deposit`, `24h` CD, `isJobHostile`, `WebCharJob` SQL table), `maxPayload=256KiB` + `ws.on('error')`, `sistem_pvp.js` fail-closed, `sistem_ticaret.js` dup-slot/neg-gold/save hook, `guildboss.join` honest refusal, and honest `503` SMTP auth routes are **LIVE** (`PID 213345`, `13/13` `ALL_AUTOMATED_PASS`).
- **Zero APK rebuild required** (`v0.9.0+9`, `37494f04...`, `10` live `e.gz` packs, `manifest.json` `5a2a6e7f...`).
- Client gaps for future `APK v10`: Arabic localization (`0` strings), Magic Pop (`0` files). Physical `SM-A165F` test: **`NOT TESTED`**.

## Additive `login_roc` (Roc Mountain) Pack LIVE (2026-12-31)
- Deployed `elsaidy_s6_login_roc.pck` (`3.72 MiB` / `3.06 MiB` `e.gz`, `manifest.json` `58b60b430773639b...`, **`11` total live packs**, **zero APK v9 rebuild**).
- Verified in Godot `4.7.2` headless: `heights.bin` (`288×288`, `0` mismatch vs vSRO `Map.pk2`), `splat.bin`, `env.bin` (`envId=25` night), `water.json` (`0`), `statics.json` (`826` objects), `8/8` `rok_*.glb`, `tiles_login_roc.png` (`9`-layer `ETC2+S3TC`), `roc_bgm_total.ogg`.
- Known gap: `roc_smoke.json` missing (`roc_smoke.efp` present in `phase8_integration.pck`). Physical `SM-A165F` check: **NOT TESTED** (USB disconnected).
- Rollback: `/opt/JOBSRO_STAGING/backups/login_roc_prod_20261230_223240/rollback.sh`.
