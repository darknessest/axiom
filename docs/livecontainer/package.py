"""Publish only the verified assets of the current Axiom release."""
import hashlib
import html
import json
import plistlib
import shutil
import sys
import zipfile
from pathlib import Path


def package(src: Path, out: Path) -> None:
    ipa = src / "Axiom.ipa"
    feed = json.loads((src / "source.json").read_text())
    app, = feed["apps"]
    version = app["versions"][0]
    sha = hashlib.sha256(ipa.read_bytes()).hexdigest()
    with zipfile.ZipFile(ipa) as archive:
        info = plistlib.loads(archive.read("Payload/Axiom.app/Info.plist"))
        if archive.testzip() is not None:
            raise ValueError("Invalid archive")
    if not (
        sha == version["sha256"] == app["sha256"]
        and (src / "Axiom.ipa.sha256").read_text().split() == [sha, "Axiom.ipa"]
        and ipa.stat().st_size == version["size"] == app["size"]
        and info["CFBundleIdentifier"] == app["bundleIdentifier"] == "io.github.darknessest.axiom3d"
        and info["CFBundleShortVersionString"] == version["version"] == app["version"]
        and info["CFBundleVersion"] == version["buildVersion"]
        and info["MinimumOSVersion"] == version["minOSVersion"]
    ):
        raise ValueError("Release metadata and IPA must match")

    # The source manager resolves relative links against the source URL.
    # A content-specific URL avoids serving a stale binary after an upgrade.
    filename = f"Axiom-{sha[:16]}.ipa"
    version["buildNumber"] = info["CFBundleVersion"]
    version["downloadURL"] = app["downloadURL"] = filename
    app["versions"] = [version]
    feed["iconURL"] = app["iconURL"] = "icon.png"
    feed["website"] = "./"
    template = Path(__file__).with_name("index.html").read_text()
    for field, value in {
        "VERSION": version["version"], "OS": version["minOSVersion"],
        "SIZE": f'{version["size"]/1_000_000:.1f}', "IPA": filename,
    }.items():
        template = template.replace("{{" + field + "}}", html.escape(value))

    out.mkdir(parents=True, exist_ok=False)
    shutil.copyfile(ipa, out / filename)
    shutil.copyfile(src / "icon.png", out / "icon.png")
    (out / "index.html").write_text(template)
    (out / "source.json").write_text(json.dumps(feed, indent=2) + "\n")
    (out / "SHA256SUMS").write_text(f"{sha}  {filename}\n")


if __name__ == "__main__":
    package(Path(sys.argv[1]), Path(sys.argv[2]))
