"""Verify local PW6 release files without executing the installer."""
import base64
import hashlib
import re
import sys
import zipfile
from pathlib import Path


def check(folder):
    rows = (folder / "SHA256SUMS.txt").read_text(encoding="ascii").splitlines()
    expected = {"koreados-Full.sh", "koreados-9.3.4-full1-PW6.zip", "koreados-9.3.4-PW6.zip"}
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
    script = (folder / "koreados-Full.sh").read_bytes()
    encoded = script.partition(b"\nexit 1\n")[2]
    payload = base64.b64decode(b"".join(encoded.splitlines()), validate=True)
    if payload != (folder / "koreados-9.3.4-full1-PW6.zip").read_bytes():
        raise ValueError("Installer payload differs from Full ZIP")
    print("PASS embedded Full ZIP")


if __name__ == "__main__":
    check(Path(sys.argv[1]) if len(sys.argv) > 1 else
          Path(__file__).resolve().parent.parent / "release/koreados-9.3.4-full1")
