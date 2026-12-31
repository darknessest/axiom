"""Package an iOS game-data update against Axiom's verified unsigned 4.7.2 engine."""
import hashlib
import plistlib
import sys
import zipfile
from pathlib import Path


def verify(file, expected):
    if hashlib.sha256(Path(file).read_bytes()).hexdigest() != expected:
        raise SystemExit(f"{file} changed. Use a full Xcode build.")


def package(base, pack, number):
    verify(base, "cba8679e88f9132628d5a0b76f2cb6d261c5c9cca8e50a4c83616b904fd03c3a")
    verify(pack.parent / "icon.png", "8726e455168b3d0408fdae4002bfda4a757c9c131b8eae03723e6700ba46f7cc")
    verify("project.godot", "9c02208bcca3a2e61fde72e30463fdbdf66be046c7b39bc27a4da015ba6b677f")
    verify("export_presets.cfg", "7d0e95d01d23e26fd6f1510d6a72d9ad6dbf50d485a676a851e73461fb90e4f4")
    verify("icon.svg", "23360b4f6c4b20c7694c27b46c38bc0c7b11e79e94933535f06e29e8f3079439")
    if any(p.suffix in {".gdextension", ".gdip", ".dylib", ".framework", ".xcframework"}
           for p in Path(".").rglob("*")):
        raise SystemExit("Native extensions require a full Xcode build")
    out = pack.with_suffix(".ipa")
    with zipfile.ZipFile(base) as src, zipfile.ZipFile(out, "w") as dst:
        for entry in src.infolist():
            data = src.read(entry)
            if entry.filename == "Payload/Axiom.app/Axiom.pck":
                data = pack.read_bytes()
            if entry.filename == "Payload/Axiom.app/Info.plist":
                info = plistlib.loads(data)
                info["CFBundleShortVersionString"] = f"0.3.{number}"
                info["CFBundleVersion"] = str(number)
                data = plistlib.dumps(info, fmt=plistlib.FMT_BINARY)
            dst.writestr(entry, data)
    digest = hashlib.sha256(out.read_bytes()).hexdigest()
    out.with_suffix(".ipa.sha256").write_text(f"{digest}  {out.name}\n")


if __name__ == "__main__":
    package(Path(sys.argv[1]), Path(sys.argv[2]), int(sys.argv[3]))
