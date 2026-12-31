"""Generate an AltStore Classic source from a packaged Axiom device build."""

import hashlib
import json
import plistlib
import sys
import zipfile
from datetime import datetime, timezone
from pathlib import Path


def source(ipa: Path, repository: str, tag: str) -> dict:
    website = f"https://github.com/{repository}"
    base = f"{website}/releases/download/{tag}"
    icon = f"{base}/icon.png"
    with zipfile.ZipFile(ipa) as archive:
        info = plistlib.loads(archive.read("Payload/Axiom.app/Info.plist"))
    version = {
        "version": info["CFBundleShortVersionString"],
        "buildVersion": info["CFBundleVersion"],
        "buildNumber": info["CFBundleVersion"],  # LiveContainer Sources
        "date": datetime.now(timezone.utc).date().isoformat(),
        "downloadURL": f"{base}/{ipa.name}",
        "size": ipa.stat().st_size,
        "sha256": hashlib.sha256(ipa.read_bytes()).hexdigest(),
        "minOSVersion": info["MinimumOSVersion"],
        "localizedDescription": "The Last Shift. Fly over the atrium, throw furniture and trace thirty missing workers through ten wings. Returning players can choose Atrium in the pause menu.",
    }
    app = {
        "name": info["CFBundleDisplayName"],
        "bundleIdentifier": info["CFBundleIdentifier"],
        "developerName": repository.split("/")[0],
        "localizedDescription": "Rewrite the laws of physics and explore a research complex where thirty workers disappeared.",
        "category": "games",
        "iconURL": icon,
        "tintColor": "#ED4935",
        "appPermissions": {
            "entitlements": [],
            "privacy": {k: v for k, v in info.items() if k.endswith("UsageDescription")},
        },
        "versions": [version],
        # Legacy feed readers expect the latest version on the app itself.
        "version": version["version"],
        "versionDate": version["date"],
        "downloadURL": version["downloadURL"],
        "size": version["size"],
        "sha256": version["sha256"],
    }
    return {
        "name": "Axiom",
        "identifier": f"{app['bundleIdentifier']}.source",
        "website": website,
        "iconURL": icon,
        "apps": [app],
        "news": [],
    }


if __name__ == "__main__":
    path, repository, tag = sys.argv[1:]
    ipa = Path(path)
    data = source(ipa, repository, tag)
    ipa.with_name("source.json").write_text(json.dumps(data, indent=2) + "\n")
