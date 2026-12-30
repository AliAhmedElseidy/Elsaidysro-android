#!/usr/bin/env python3
"""Build additive Phase 16 stabilization patch PCK:
  elsaidy_s6_phase16_stabilization.pck

Contents (strictly 6 verified JSON files — zero nav_p8.bin, zero fake buff_families.json,
zero dangling qpt/slot, zero bad ranking.png revert):
  1. zones/jangan/move.json
  2. zones/donwhang/move.json
  3. zones/europe/move.json
  4. zones/hotan/move.json
  5. zones/samarkand/move.json
     - Generated strictly from /opt/sro-mobile/app/server/world.json + data/game-config.json
     - Filters kind == 'ice' to match server/terrain.js:283 (nav.gd has no ice field)
  6. data/hd_icons.json
     - 38 verified entries from elsaidy_s6_visual_recovery.pck
       + 13 verified mastery @2x entries from JOBSRO_ELSAIDY_TEST_v8.apk = 51/51 present

Does NOT modify any existing APK, PCK, or /opt/sro-mobile/ file.
"""
import hashlib
import json
import os
import shutil
import struct
import subprocess
import zipfile
from pathlib import Path

WORLD_JSON = Path("/opt/sro-mobile/app/server/world.json")
GAME_CFG = Path("/opt/sro-mobile/app/server/data/game-config.json")
PROD = Path("/var/www/godot/production")
APK = Path("/var/www/jobsro-downloads/JOBSRO_ELSAIDY_TEST_v8.apk")
GDRE = Path("/opt/JOBSRO_REVERSE_ENGINEERING/gdre_tool/v2.7.4/gdre_tools.x86_64")

P16 = Path("/opt/JOBSRO_STAGING/phase16")
STAGE = P16 / "_stage_p16_stab"
OUT_DIR = P16 / "pck_out"
REP_DIR = P16 / "reports"
OUT_PCK = OUT_DIR / "elsaidy_s6_phase16_stabilization.pck"

EXISTING_PCKS = [
    "elsaidy_s6_base_imported.pck",
    "elsaidy_s6_jangan_world.pck",
    "elsaidy_s6_visual_recovery.pck",
    "elsaidy_s6_phase8_integration.pck",
    "elsaidy_s6_phase9_core_assets.pck",
    "elsaidy_s6_phase9_provinces.pck",
]

ZONE_MAP = [
    ("jangan_province", "jangan"),
    ("donwhang_province", "donwhang"),
    ("europe_province", "europe"),
    ("hotan_province", "hotan"),
    ("samarkand_province", "samarkand"),
]

FORBIDDEN_ROOT = {
    "project.binary",
    ".godot/uid_cache.bin",
    ".godot/global_script_class_cache.cfg",
}


def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        while chunk := f.read(1048576):
            h.update(chunk)
    return h.hexdigest()


def read_pck_dir(pck_path: Path):
    entries = {}
    with pck_path.open("rb") as f:
        hdr = f.read(40)
        assert hdr[:4] == b"GDPC", f"Bad magic in {pck_path}"
        ver, maj, min_, pat, _flags = struct.unpack("<IIIII", hdr[4:24])
        files_base, dir_off = struct.unpack("<QQ", hdr[24:40])
        f.seek(dir_off)
        fcount = struct.unpack("<I", f.read(4))[0]
        for _ in range(fcount):
            plen = struct.unpack("<I", f.read(4))[0]
            path = f.read(plen).rstrip(b"\x00").decode("utf-8")
            off, fsz = struct.unpack("<QQ", f.read(16))
            md5 = f.read(16)
            f.seek(4, 1)
            entries[path] = (files_base + off, fsz, md5)
    return (ver, maj, min_, pat), entries


def read_pck_file(pck_path: Path, info) -> bytes:
    pos, fsz, _md5 = info
    with pck_path.open("rb") as f:
        f.seek(pos)
        return f.read(fsz)


def norm_res(p: str) -> str:
    return p[6:] if p.startswith("res://") else p


def main():
    if STAGE.exists():
        shutil.rmtree(STAGE)
    STAGE.mkdir(parents=True, exist_ok=True)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    REP_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Index all existing PCKs + APK
    present = set()
    pck_dirs = {}
    for name in EXISTING_PCKS:
        ver, ents = read_pck_dir(PROD / name)
        assert ver == (4, 4, 7, 2), f"Unexpected PCK version in {name}: {ver}"
        pck_dirs[name] = ents
        for k in ents:
            present.add(k)
            if k.endswith(".import"):
                present.add(k[:-7])

    with zipfile.ZipFile(APK) as z:
        for zi in z.namelist():
            if zi.startswith("assets/"):
                rel = zi[len("assets/"):]
                present.add(rel)
                if rel.endswith(".import"):
                    present.add(rel[:-7])
        apk_hd = json.loads(z.read("assets/data/hd_icons.json").decode("utf-8"))

    # 2. Generate 5 move.json files strictly from server/world.json + game-config.json
    world = json.loads(WORLD_JSON.read_text(encoding="utf-8"))
    gcfg = json.loads(GAME_CFG.read_text(encoding="utf-8"))
    default_radius = float(gcfg["entityRadiusU"])
    default_up = float(gcfg["slopeLimitUpPerU"])
    default_down = float(gcfg["slopeLimitDownPerU"])

    move_report = {}
    for zid, zdir in ZONE_MAP:
        z = world["zones"][zid]
        water_all = z.get("water") or []
        water_non_ice = []
        ice_skipped = 0
        for r in water_all:
            if r.get("kind") == "ice":
                ice_skipped += 1
                continue
            water_non_ice.append([
                r["x0"], r["z0"], r["x1"], r["z1"], r["y"],
            ])
        slope_ovr = [
            [o["x0"], o["z0"], o["x1"], o["z1"], o["upPerU"], o["downPerU"]]
            for o in (z.get("slopeOverrides") or [])
        ]
        slope_up = z.get("slopeLimitUpPerU", default_up)
        slope_down = z.get("slopeLimitDownPerU", default_down)
        doc = {
            "zone": zid,
            "source": "generated strictly from server/world.json + data/game-config.json (Phase 16)",
            "radius": default_radius,
            "slope_up": slope_up,
            "slope_down": slope_down,
            "slope_overrides": slope_ovr,
            "water": water_non_ice,
            "protect": [],
            "derived_terrain_floor": False,
        }
        out = STAGE / "zones" / zdir / "move.json"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(doc, separators=(",", ":")) + "\n", encoding="utf-8")
        move_report[zid] = {
            "path": f"zones/{zdir}/move.json",
            "radius": default_radius,
            "slope_up": slope_up,
            "slope_down": slope_down,
            "slope_overrides": len(slope_ovr),
            "water_total_server": len(water_all),
            "water_ice_filtered": ice_skipped,
            "water_written": len(water_non_ice),
        }

    # 3. Build data/hd_icons.json (38 visual_recovery + 13 mastery @2x from v8 APK = 51/51)
    vr_ents = pck_dirs["elsaidy_s6_visual_recovery.pck"]
    vr_hd = json.loads(
        read_pck_file(PROD / "elsaidy_s6_visual_recovery.pck", vr_ents["data/hd_icons.json"]).decode("utf-8")
    )
    vr_icons = vr_hd.get("icons", {})
    apk_icons = apk_hd.get("icons", {})

    merged_icons = {}
    for k, v in vr_icons.items():
        assert norm_res(v) in present, f"VR hd_icon missing target: {k} -> {v}"
        merged_icons[k] = v

    added_mastery = []
    for k, v in sorted(apk_icons.items()):
        if k in merged_icons:
            continue
        if norm_res(v) in present:
            merged_icons[k] = v
            added_mastery.append(k)

    assert len(vr_icons) == 38, f"Expected 38 VR icons, got {len(vr_icons)}"
    assert len(added_mastery) == 13, f"Expected 13 extra mastery @2x icons, got {len(added_mastery)}: {added_mastery}"
    assert len(merged_icons) == 51, f"Expected 51 merged icons, got {len(merged_icons)}"

    hd_out = {
        "_doc": "Phase 16 stabilization: 38 verified visual_recovery entries + 13 verified mastery @2x entries (51/51 targets exist in mounted v8 APK + 6 PCKs; unpopulated PC-only @2x/@4x omitted).",
        "icons": dict(sorted(merged_icons.items())),
    }
    hd_path = STAGE / "data" / "hd_icons.json"
    hd_path.parent.mkdir(parents=True, exist_ok=True)
    hd_path.write_text(json.dumps(hd_out, indent=2) + "\n", encoding="utf-8")

    # 4. Pack via GDRE into GDPC v4 engine 4.7.2
    if OUT_PCK.exists():
        OUT_PCK.unlink()
    env = os.environ.copy()
    env["GODOT_SILENCE_ROOT_WARNING"] = "1"
    r_pk = subprocess.run(
        [
            str(GDRE), "--headless",
            f"--pck-create={STAGE}",
            "--pck-version=4",
            "--pck-engine-version=4.7.2",
            f"--output={OUT_PCK}",
        ],
        env=env, capture_output=True, text=True,
    )
    if r_pk.returncode != 0 or not OUT_PCK.is_file():
        raise RuntimeError(f"GDRE pck-create failed rc={r_pk.returncode}\n{r_pk.stdout}\n{r_pk.stderr}")

    # 5. Independently verify header, MD5 of every entry, GDRE listing, overlaps, and parity
    ver, new_ents = read_pck_dir(OUT_PCK)
    assert ver == (4, 4, 7, 2), f"Bad output header: {ver}"
    expected_paths = sorted([
        "data/hd_icons.json",
        "zones/donwhang/move.json",
        "zones/europe/move.json",
        "zones/hotan/move.json",
        "zones/jangan/move.json",
        "zones/samarkand/move.json",
    ])
    actual_paths = sorted(new_ents.keys())
    assert actual_paths == expected_paths, f"Unexpected PCK contents: {actual_paths}"
    assert not (FORBIDDEN_ROOT & set(actual_paths)), "Forbidden root metadata present!"

    file_hashes = {}
    for p in actual_paths:
        pos, fsz, md5 = new_ents[p]
        data = read_pck_file(OUT_PCK, new_ents[p])
        assert len(data) == fsz and hashlib.md5(data).digest() == md5, f"MD5 mismatch: {p}"
        parsed = json.loads(data.decode("utf-8"))
        if p == "data/hd_icons.json":
            assert len(parsed["icons"]) == 51
            for k, v in parsed["icons"].items():
                assert norm_res(v) in present, f"Packed hd_icons target missing: {k} -> {v}"
        else:
            zid = parsed["zone"]
            z = world["zones"][zid]
            expected_water = [r for r in z["water"] if r.get("kind") != "ice"]
            assert len(parsed["water"]) == len(expected_water), f"Water count mismatch {zid}"
            assert len(parsed["slope_overrides"]) == len(z.get("slopeOverrides") or []), f"Slope override mismatch {zid}"
            assert parsed["slope_up"] == z.get("slopeLimitUpPerU", default_up)
            assert parsed["slope_down"] == z.get("slopeLimitDownPerU", default_down)
            assert parsed["radius"] == default_radius
        file_hashes[p] = {"size": fsz, "md5": md5.hex(), "sha256": hashlib.sha256(data).hexdigest()}

    overlaps = {}
    for p in actual_paths:
        hits = [name for name in EXISTING_PCKS if p in pck_dirs[name]]
        if hits:
            overlaps[p] = hits
    assert overlaps == {"data/hd_icons.json": ["elsaidy_s6_visual_recovery.pck"]}, f"Unexpected overlaps: {overlaps}"

    r_ls = subprocess.run([str(GDRE), "--headless", f"--list-files={OUT_PCK}"], env=env, capture_output=True, text=True)
    listed = sorted([l.strip() for l in r_ls.stdout.splitlines() if l.strip().startswith("res://")])
    assert len(listed) == 6, f"GDRE list-files mismatch: {listed}"

    # Verify all 6 existing PCKs' SHA-256 unchanged against manifest.json
    manifest = json.loads((PROD / "manifest.json").read_text(encoding="utf-8"))
    manifest_checks = []
    items = [manifest["shell6"]["base"]] + manifest["shell5"]["packs"]
    for it in items:
        fp = PROD / it["file"]
        sz = fp.stat().st_size
        sh = sha256_file(fp)
        assert sz == it["size"] and sh == it["sha256"], f"Existing PCK drift: {it['file']}"
        manifest_checks.append({"file": it["file"], "size": sz, "sha256_ok": True})

    out_sz = OUT_PCK.stat().st_size
    out_sha = sha256_file(OUT_PCK)
    report = {
        "pck": str(OUT_PCK),
        "file": OUT_PCK.name,
        "size": out_sz,
        "sha256": out_sha,
        "header": {"format": ver[0], "major": ver[1], "minor": ver[2], "patch": ver[3]},
        "entry_count": len(actual_paths),
        "gdre_listed": listed,
        "overlaps_with_existing_pcks": overlaps,
        "move_json_parity": move_report,
        "hd_icons": {
            "vr_base": len(vr_icons),
            "mastery_restored": added_mastery,
            "total": len(merged_icons),
            "missing_targets": 0,
        },
        "files": file_hashes,
        "existing_pcks_verified_unchanged": manifest_checks,
    }
    (REP_DIR / "pck_build_report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    shutil.rmtree(STAGE, ignore_errors=True)
    print(json.dumps({
        "status": "PASS",
        "file": OUT_PCK.name,
        "size": out_sz,
        "sha256": out_sha,
        "entries": len(actual_paths),
        "overlaps": overlaps,
        "hd_icons_total": len(merged_icons),
        "move_summary": {k: f"water={v['water_written']}(ice_skip={v['water_ice_filtered']}),ovr={v['slope_overrides']}" for k, v in move_report.items()},
    }, indent=2))


if __name__ == "__main__":
    main()
