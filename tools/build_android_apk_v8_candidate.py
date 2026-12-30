#!/usr/bin/env python3
"""Build separate Phase 12 candidate APK:
   /opt/JOBSRO_STAGING/phase12/builds/JOBSRO_ELSAIDY_TEST_v8_CANDIDATE.apk
   NEVER touches production v7 APK, production PCKs, or manifest.json.
"""
import hashlib, json, os, shutil, subprocess, sys, time, zipfile
from pathlib import Path

GODOT_BIN = Path("/opt/JOBSRO_BUILD/Godot_v4.7.2-stable_linux.x86_64")
KEYSTORE = Path("/opt/JOBSRO_BUILD/elsaidy_jobsro_test.keystore")
KEY_PASS_FILE = Path("/opt/JOBSRO_BUILD/.keystore_pass")
KEY_ALIAS = "elsaidy_jobsro_test"
BUILD_TOOLS = Path("/opt/opensro/twa/android-sdk/build-tools/35.0.0")
ZIPALIGN = BUILD_TOOLS / "zipalign"
APKSIGNER = BUILD_TOOLS / "apksigner"
AAPT2 = BUILD_TOOLS / "aapt2"
GDRE = Path("/opt/JOBSRO_REVERSE_ENGINEERING/gdre_tool/v2.7.4/gdre_tools.x86_64")

P12 = Path("/opt/JOBSRO_STAGING/phase12")
SRC = P12 / "client_p12"
WORK = Path("/opt/JOBSRO_BUILD/apk_v8_cand_proj")
RAW_APK = Path("/opt/JOBSRO_BUILD/raw_v8_cand.apk")
ALIGNED_APK = Path("/opt/JOBSRO_BUILD/aligned_v8_cand.apk")
OUT_DIR = P12 / "builds"
OUT_APK = OUT_DIR / "JOBSRO_ELSAIDY_TEST_v8_CANDIDATE.apk"
OUT_SHA = OUT_DIR / "JOBSRO_ELSAIDY_TEST_v8_CANDIDATE.sha256"
EXPORT_LOG = P12 / "reports/godot_export_android_v8_candidate.log"
META_JSON = P12 / "reports/apk_v8_candidate_meta.json"

def sha256_file(p: Path) -> str:
    h = hashlib.sha256()
    with p.open("rb") as f:
        while c := f.read(1048576):
            h.update(c)
    return h.hexdigest()

def cleanup():
    for p in (WORK, RAW_APK, ALIGNED_APK):
        if p.is_dir():
            shutil.rmtree(p, ignore_errors=True)
        elif p.exists():
            try:
                p.unlink()
            except OSError:
                pass

def main() -> int:
    t0 = time.time()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    EXPORT_LOG.parent.mkdir(parents=True, exist_ok=True)
    cleanup()
    try:
        shutil.copytree(SRC, WORK, symlinks=True)
        preset_p = WORK / "export_presets.cfg"
        preset_p.write_text(
            preset_p.read_text(encoding="utf-8").replace(
                f'export_path="{OUT_APK}"', f'export_path="{RAW_APK}"'
            ),
            encoding="utf-8",
        )
        ks_pass = KEY_PASS_FILE.read_text(encoding="utf-8").strip()
        env = os.environ.copy()
        env["GODOT_SILENCE_ROOT_WARNING"] = "1"
        env["GODOT_ANDROID_KEYSTORE_RELEASE_PATH"] = str(KEYSTORE)
        env["GODOT_ANDROID_KEYSTORE_RELEASE_USER"] = KEY_ALIAS
        env["GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD"] = ks_pass

        r = subprocess.run(
            [str(GODOT_BIN), "--headless", "--path", str(WORK), "--export-release", "Android-Elsaidy-Test-v8-Candidate", str(RAW_APK)],
            env=env, capture_output=True, text=True, check=False,
        )
        EXPORT_LOG.write_text(((r.stdout or "") + "\n" + (r.stderr or "")).replace(ks_pass, "<REDACTED>"), encoding="utf-8")
        print(f"Godot export exit={r.returncode} raw_size={RAW_APK.stat().st_size if RAW_APK.is_file() else 0}")
        if r.returncode != 0 or not RAW_APK.is_file():
            print(EXPORT_LOG.read_text()[-1500:], file=sys.stderr)
            return 1

        subprocess.run([str(ZIPALIGN), "-p", "-f", "4", str(RAW_APK), str(ALIGNED_APK)], check=True)
        if OUT_APK.exists():
            OUT_APK.unlink()
        subprocess.run([
            str(APKSIGNER), "sign",
            "--ks", str(KEYSTORE),
            "--ks-key-alias", KEY_ALIAS,
            "--ks-pass", f"file:{KEY_PASS_FILE}",
            "--v1-signing-enabled", "true",
            "--v2-signing-enabled", "true",
            "--v3-signing-enabled", "true",
            "--out", str(OUT_APK),
            str(ALIGNED_APK),
        ], check=True)

        # Verify signature + badging
        v_sig = subprocess.run([str(APKSIGNER), "verify", "--print-certs", str(OUT_APK)], capture_output=True, text=True, check=True)
        v_bad = subprocess.run([str(AAPT2), "dump", "badging", str(OUT_APK)], capture_output=True, text=True, check=False)
        pkg_line = next((l for l in v_bad.stdout.splitlines() if l.startswith("package:")), "")
        cert_sha = next((l for l in v_sig.stdout.splitlines() if "SHA-256 digest:" in l), "")

        with zipfile.ZipFile(OUT_APK, "r") as z:
            bad_crc = z.testzip()
            names = z.namelist()
            large_pcks = [(i.filename, i.file_size) for i in z.infolist() if (i.filename.endswith(".pck") or "seed_packs" in i.filename.lower())]
            pb = z.read("assets/project.binary")
            has_hag = b"hag.elsaidy.org" in pb
            has_jobsro = b"job-sro.com" in pb
            forbidden = [n for n in names if any(k in n.lower() for k in (".keystore", ".jks", "keystore_pass", "export_presets.cfg"))]

        r_gdre = subprocess.run([str(GDRE), "--headless", f"--list-files={OUT_APK}"], env=env, capture_output=True, text=True)
        res_entries = [l for l in r_gdre.stdout.splitlines() if l.startswith("res://")]
        gdre_errs = [l for l in (r_gdre.stdout + "\n" + r_gdre.stderr).splitlines() if l.startswith("ERROR:") or "CORRUPT" in l.upper()]

        sz = OUT_APK.stat().st_size
        sha = sha256_file(OUT_APK)
        OUT_SHA.write_text(f"{sha}  {OUT_APK}\n", encoding="utf-8")

        meta = {
            "apk_path": str(OUT_APK),
            "apk_size_bytes": sz,
            "apk_size_mib": round(sz / 1048576, 2),
            "apk_sha256": sha,
            "package_line": pkg_line,
            "cert_sha256_line": cert_sha,
            "zip_entries": len(names),
            "testzip_bad": bad_crc,
            "embedded_pck_or_seed_packs": large_pcks,
            "project_binary_has_hag": has_hag,
            "project_binary_has_jobsro": has_jobsro,
            "forbidden_files": forbidden,
            "gdre_exit": r_gdre.returncode,
            "gdre_res_entries": len(res_entries),
            "gdre_errors": len(gdre_errs),
            "elapsed_s": round(time.time() - t0, 1),
        }
        META_JSON.write_text(json.dumps(meta, indent=2), encoding="utf-8")
        print(json.dumps(meta, indent=2))
        if bad_crc is not None or large_pcks or forbidden or not has_hag or has_jobsro or r_gdre.returncode != 0 or gdre_errs:
            return 2
        return 0
    finally:
        cleanup()

if __name__ == "__main__":
    raise SystemExit(main())
