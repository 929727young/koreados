"""Verify universal release files without executing the installer."""
import base64
from io import BytesIO
import hashlib
import json
import re
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path


def check(folder):
    rows = (folder / "SHA256SUMS.txt").read_text(encoding="ascii").splitlines()
    expected = {"KOReadOS-Install.sh", "KOReadOS-9.4.0-multi-beta2.zip", "KOReadOS-9.4.0-PW6-beta2.zip", "KOReadOS-KUAL-entry.zip"}
    kpw3 = "KOReadOS-9.4.0-KPW3-beta2.zip"
    if any(row.endswith("  " + kpw3) for row in rows):
        expected.add(kpw3)
    checked = set()
    for row in rows:
        match = re.fullmatch(r"([0-9a-f]{64})  (.+)", row)
        if not match or match[2] not in expected or match[2] in checked:
            raise ValueError("Unexpected or duplicate checksum entry")
        digest, name = match.groups()
        path = folder / name
        if path.is_symlink() or hashlib.sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError("Digest mismatch: " + name)
        if name.endswith(".zip"):
            with zipfile.ZipFile(path) as z:
                if z.testzip() is not None or len(set(z.namelist())) != len(z.namelist()):
                    raise ValueError("Invalid ZIP: " + name)
        checked.add(name)
        print("PASS", name)
    if checked != expected:
        raise ValueError("Missing checksum entry")
    script = (folder / "KOReadOS-Install.sh").read_bytes()
    encoded = script.partition(b"\nexit 1\n")[2]
    payload = base64.b64decode(b"".join(encoded.splitlines()), validate=True)
    with zipfile.ZipFile(BytesIO(payload)) as archive:
        if len(archive.namelist()) != len(set(archive.namelist())):
            raise ValueError("Duplicate installer entry")
        for variant, name in [("pw6", "KOReadOS-9.4.0-PW6-beta2.zip"), ("multi", "KOReadOS-9.4.0-multi-beta2.zip")]:
            selected = {n.removeprefix(variant+"/"):n for n in archive.namelist()
                        if n.startswith(("KIOS/", "documents/", variant+"/"))}
            with zipfile.ZipFile(folder / name) as manual:
                if set(selected) != set(manual.namelist()) or any(
                        archive.read(path) != manual.read(n) for n, path in selected.items()):
                    raise ValueError("Installer payload differs from " + name)
            print("PASS embedded", variant)
    with zipfile.ZipFile(folder / "KOReadOS-KUAL-entry.zip") as kz:
        cfg = ET.fromstring(kz.read("extensions/KOReadOS/config.xml"))
        if cfg.findtext("menus/menu") != "menu.json":
            raise ValueError("Unexpected KUAL config")
        menu = json.loads(kz.read("extensions/KOReadOS/menu.json").decode("utf8"))
        if menu["items"][0]["items"][0]["action"] != "/mnt/us/documents/KIOS.sh":
            raise ValueError("Unexpected KUAL menu action")
        print("PASS KUAL optional entry")


if __name__ == "__main__":
    check(Path(sys.argv[1]) if len(sys.argv) > 1 else
          Path(__file__).resolve().parent.parent / "release/koreados-9.4.0-beta2")
