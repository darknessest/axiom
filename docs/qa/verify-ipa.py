"""Replay a trusted Axiom IPA with the matching desktop Godot editor."""

import argparse
import hashlib
import os
import plistlib
import re
import shutil
import subprocess
import tempfile
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GODOT = os.environ.get("GODOT", "godot")
APP = "Payload/Axiom.app/"


def extract(ipa, pack, expected):
    digest = hashlib.sha256(ipa.read_bytes()).hexdigest()
    if expected and digest != expected.lower():
        raise SystemExit("IPA SHA-256 mismatch")
    with zipfile.ZipFile(ipa) as archive:
        manifest = plistlib.loads(archive.read(APP + "Info.plist"))
        if manifest["CFBundleIdentifier"] != "io.github.darknessest.axiom3d":
            raise SystemExit("Unexpected bundle identifier")
        if archive.testzip() or not archive.getinfo(APP + "Axiom").file_size:
            raise SystemExit("Invalid device archive")
        pack.write_bytes(archive.read(APP + "Axiom.pck"))
    print("Axiom", manifest["CFBundleShortVersionString"], digest, flush=True)


def play(folder, fps):
    env = dict(os.environ, AXIOM_TEST_PROFILE=str(folder / f"save-{fps}.cfg"))
    cmd = [GODOT, "--headless", "--fixed-fps", str(fps), "--main-pack",
           str(folder / "Axiom.pck"), "--script", str(folder / "play.gd")]
    run = subprocess.run(cmd, cwd=folder, env=env, text=True, timeout=180,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    lines = re.findall(r"^Walked (\d+)  (.+?)  ([\d.]+) s$", run.stdout, re.M)
    if (run.returncode or "ERROR:" in run.stdout
            or "Passed 30 consecutive chamber exits." not in run.stdout
            or [int(row[0]) for row in lines] != list(range(1, 31))):
        print(run.stdout)
        raise SystemExit(f"Campaign failed at {fps} simulated fps")
    print(f"{fps} simulated fps passed all 30 exits", flush=True)
    return lines


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", type=Path)
    parser.add_argument("--sha256", help="expected IPA digest from a trusted source")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="axiom-device-qa-") as path:
        folder = Path(path).resolve()
        extract(args.ipa, folder / "Axiom.pck", args.sha256)
        # Load the harness externally. No local project resources are on res://.
        shutil.copyfile(ROOT / "tests/walkthrough.gd", folder / "play.gd")
        baseline = play(folder, 60)
        for fps in (30, 120):
            for reference, row in zip(baseline, play(folder, fps)):
                if reference != row:
                    raise SystemExit(f"Timing drift at {fps} fps: {reference} vs {row}")
        print("All recorded chamber times match at 0.01 s precision.")


if __name__ == "__main__":
    main()
