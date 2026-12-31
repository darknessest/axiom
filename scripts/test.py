"""Run gameplay and regression suites with fresh profiles, before any device build."""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
GODOT = os.environ.get("GODOT", "godot")
SUITES = ["campaign", "faults", "architecture", "machines", "atrium", "controller", "menu", "progress", "walkthrough"]


def run(suite, folder):
    cmd = [GODOT, "--headless", "--fixed-fps", "60", "--script", f"tests/{suite}.gd"]
    print(f"\n--- {suite} ---", flush=True)
    env = dict(os.environ, AXIOM_TEST_PROFILE=str(folder / f"{suite}.cfg"))
    try:
        job = subprocess.run(cmd, cwd=ROOT, env=env, text=True, timeout=160,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except subprocess.TimeoutExpired as exc:
        print((exc.output or b"").decode(errors="replace"))
        sys.exit(f"{suite} exceeded the time limit")
    print(job.stdout, flush=True)
    if job.returncode or "SCRIPT ERROR:" in job.stdout or "ERROR:" in job.stdout:
        sys.exit(f"{suite} failed")
    if suite == "walkthrough" and "Passed 30 consecutive chamber exits." not in job.stdout:
        sys.exit("Incomplete campaign playthrough")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="axiom-qa-") as tmp:
        for name in SUITES:
            run(name, Path(tmp))
    print("All gameplay checks passed.")
