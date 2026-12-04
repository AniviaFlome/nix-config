"""Repin sources.nix and the kernel config to one openSUSE Tumbleweed snapshot.

openSUSE KMPs are built for one exact kernel release, so the kernel, every KMP,
systemd-boot and shim are all taken from the same snapshot's primary.xml.

Run from anywhere:
  nix shell nixpkgs#python3 nixpkgs#rpm nixpkgs#cpio nixpkgs#zstd -c python3 update.py YYYYMMDD
"""

import base64
import hashlib
import io
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

SAFE_TOKEN_RE = re.compile(r"^[0-9A-Za-z._+~-]+$")
SAFE_HREF_RE = re.compile(r"^[0-9A-Za-z._/+~-]+$")
HEX_RE = re.compile(r"^[0-9a-fA-F]+$")


def validate_token(value: str | None, field: str) -> str:
    if not value or not SAFE_TOKEN_RE.fullmatch(value) or ".." in value:
        raise RuntimeError(f"invalid {field!r} in repo metadata: {value!r}")
    return value


def validate_href(value: str | None) -> str:
    if not value or not SAFE_HREF_RE.fullmatch(value) or value.startswith("/") or ".." in value.split("/"):
        raise RuntimeError(f"invalid href in repo metadata: {value!r}")
    return value

HERE = Path(__file__).resolve().parent
KMPS = {
    "bcachefs": "bcachefs-kmp-default",
    "nvidia-open": "nvidia-open-driver-G06-signed-kmp-default",
    "v4l2loopback": "v4l2loopback-kmp-default",
}
WANTED = {"kernel-default", "systemd-boot", "shim", *KMPS.values()}
NS = {"c": "http://linux.duke.edu/metadata/common", "r": "http://linux.duke.edu/metadata/repo"}


def base(snapshot: str) -> str:
    return f"https://download.opensuse.org/history/{snapshot}/tumbleweed/repo/oss"


def fetch(url: str) -> bytes:
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read()


def sri(kind: str, hexdigest: str) -> str:
    return f"{kind}-{base64.b64encode(bytes.fromhex(hexdigest)).decode()}"


def packages(snapshot: str) -> dict[str, list[dict]]:
    repomd = ET.fromstring(fetch(f"{base(snapshot)}/repodata/repomd.xml"))
    loc = repomd.find("r:data[@type='primary']/r:location", NS)
    if loc is None:
        raise RuntimeError("repomd.xml missing primary location element")
    href = validate_href(loc.get("href"))
    found: dict[str, list[dict]] = {}
    primary = subprocess.run(
        ["zstd", "-dc"], input=fetch(f"{base(snapshot)}/{href}"), stdout=subprocess.PIPE, check=True
    ).stdout
    for _, el in ET.iterparse(io.BytesIO(primary)):
        if el.tag != f"{{{NS['c']}}}package":
            continue
        name = el.findtext("c:name", namespaces=NS)
        if name in WANTED and el.findtext("c:arch", namespaces=NS) == "x86_64":
            v = el.find("c:version", NS)
            ck = el.find("c:checksum", NS)
            pkg_loc = el.find("c:location", NS)
            if v is None or ck is None or pkg_loc is None or not ck.text:
                raise RuntimeError(f"incomplete package metadata for {name}")
            ck_type = validate_token(ck.get("type"), "checksum.type")
            ck_hex = ck.text.strip()
            if not HEX_RE.fullmatch(ck_hex):
                raise RuntimeError(f"invalid checksum hex for {name}: {ck_hex!r}")
            found.setdefault(name, []).append(
                {
                    "ver": validate_token(v.get("ver"), "ver"),
                    "rel": validate_token(v.get("rel"), "rel"),
                    "href": validate_href(pkg_loc.get("href")),
                    "hash": sri(ck_type, ck_hex),
                    "ck_type": ck_type,
                    "ck_hex": ck_hex.lower(),
                }
            )
        el.clear()
    return found


def only(found: dict[str, list[dict]], name: str, pred=lambda p: True) -> dict:
    matches = [p for p in found.get(name, []) if pred(p)]
    if len(matches) != 1:
        sys.exit(f"{name}: expected exactly one match, found {[(p['ver'], p['rel']) for p in matches]}")
    return matches[0]


def main() -> None:
    if len(sys.argv) != 2 or not (sys.argv[1].isdigit() and len(sys.argv[1]) == 8):
        sys.exit(f"usage: {sys.argv[0]} YYYYMMDD")
    snapshot = sys.argv[1]
    found = packages(snapshot)

    kernel = only(found, "kernel-default")
    krel = kernel["rel"].split(".")[0]
    mod_dir = f"{kernel['ver']}-{krel}-default"
    kmps = {
        attr: only(found, name, lambda p: p["ver"].endswith(f"_k{kernel['ver']}_{krel}"))
        for attr, name in KMPS.items()
    }
    sdboot = only(found, "systemd-boot")
    shim = only(found, "shim")

    config_name = f"kernel-{mod_dir}.config"
    with tempfile.TemporaryDirectory() as tmp:
        rpm = Path(tmp) / "kernel.rpm"
        rpm_bytes = fetch(f"{base(snapshot)}/{kernel['href']}")
        actual_hex = hashlib.new(kernel["ck_type"], rpm_bytes).hexdigest().lower()
        if actual_hex != kernel["ck_hex"]:
            raise RuntimeError(
                f"kernel.rpm checksum mismatch: expected {kernel['ck_type']}:{kernel['ck_hex']}, got {actual_hex}"
            )
        rpm.write_bytes(rpm_bytes)
        payload = Path(tmp) / "payload.cpio"
        with payload.open("wb") as out:
            subprocess.run(["rpm2cpio", str(rpm)], stdout=out, check=True)
        member = f"./usr/lib/modules/{mod_dir}/config"
        with payload.open("rb") as inp:
            subprocess.run(["cpio", "-idm", "--quiet", member], stdin=inp, cwd=tmp, check=True)
        extracted = Path(tmp) / member
        if not extracted.is_file():
            raise RuntimeError(f"expected kernel config {member} not found in kernel.rpm")
        dst = HERE / config_name
        shutil.copyfile(extracted, dst)
        for old in HERE.glob("kernel-*.config"):
            if old != dst:
                old.unlink()

    def pkg(p: dict, indent: str) -> str:
        return f'{indent}urls = mirrors "{p["href"]}";\n{indent}hash = "{p["hash"]}";\n'

    kmp_text = "".join(
        f'    {attr} = {{\n      version = "{p["ver"].split("_k")[0]}";\n{pkg(p, "      ")}    }};\n'
        for attr, p in kmps.items()
    )
    (HERE / "sources.nix").write_text(
        f"""# Pinned openSUSE Tumbleweed packages, all signed by the openSUSE Secure Boot CA.
# Generated by update.py; KMPs must match the kernel release exactly.
#
# Tumbleweed's live repo rotates fast, so every package is fetched from the dated
# snapshot under /history first and the live repo second.
let
  snapshot = "{snapshot}";
  mirrors = file: [
    "https://download.opensuse.org/history/${{snapshot}}/tumbleweed/repo/oss/${{file}}"
    "https://download.opensuse.org/tumbleweed/repo/oss/${{file}}"
  ];
in
{{
  inherit snapshot;

  kernel = {{
    version = "{kernel["ver"]}";
    modDirVersion = "{mod_dir}";
    configFile = ./{config_name};
    rpm = {{
{pkg(kernel, "      ")}    }};
  }};

  # Out-of-tree modules built and signed by openSUSE for exactly this kernel.
  kmps = {{
{kmp_text}  }};

  systemd-boot = {{
    version = "{sdboot["ver"]}";
{pkg(sdboot, "    ")}  }};

  # Only used to extract the openSUSE Secure Boot CA certificate.
  shim = {{
{pkg(shim, "    ")}  }};
}}
"""
    )
    print(f"pinned {snapshot}: kernel {mod_dir}, " + ", ".join(f"{a} {p['ver']}" for a, p in kmps.items()))


if __name__ == "__main__":
    main()
