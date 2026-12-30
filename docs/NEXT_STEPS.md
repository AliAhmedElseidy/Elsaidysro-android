# Android Client Next Steps

1. **`M1` — Real-device `SM-A165F` test of `v9` (`0.9.0+9`):** Verify login, 5-province `hot-swap`, `move.json` water/ice blocking, PvP Cape window, Market, `friend/block`, `pause/resume`, and FPS/RAM.
2. **`M3` — Incremental download upgrade (zero APK rebuild):** Server-side activation of `e.gz` `4 MiB` block-gzip already supported by `scripts/boot/content6.gd:267` + Cloudflare R2 CDN hosting.
3. **`M4` — Optional `Shell 7` / `v10`:** Add `Verify / Repair Game Files` (full SHA-256 re-check of `user://packs/*.pck`) and on-demand downloads for optional provinces & arena zones (`ctf`, `survival_colosseum`, `sook_ctf`).
4. **CI signing:** Owner adds `ANDROID_KEYSTORE_B64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEYSTORE_PASS` secrets when ready for signed CI builds.
