"""Wrap the verified 9.1.4 ZIP for a fresh PW6 installation only."""
import base64, hashlib, zipfile
from pathlib import Path
base = Path(__file__).resolve().parent
out = base.parent / "release/koreados-9.1.4-preview1"
archive = out / "koreados-9.1.4-preview1-PW6.zip"
setup = out / "koreados-Setup.sh"
def sha(data):
    return hashlib.sha256(data).hexdigest()

def build():
    data = archive.read_bytes()
    if sha(data) != "66a5471a5fcb93408e525f5e88c9316a14468537fad915ccecb897666a7ca985":
        raise ValueError("Expected the original published PW6 ZIP")
    with zipfile.ZipFile(archive) as z:
        hashes = "\n".join(sha(z.read(n)) + "  " + n for n in z.namelist())
    header = (base/"setup.sh.in").read_text(encoding="utf8").replace("@ZIP@",sha(data)).replace("@HASHES@",hashes)
    header = header.rstrip()+"\n"
    header = header.replace("@LINE@", str(header.count("\n")+1))
    setup.write_bytes(header.encode("ascii")+base64.encodebytes(data))
    (out/"koreados-Setup.sha256").write_bytes((sha(setup.read_bytes())+"  "+setup.name+"\n").encode())
    print(setup.name, setup.stat().st_size, sha(setup.read_bytes()))
if __name__ == "__main__":
    build()
