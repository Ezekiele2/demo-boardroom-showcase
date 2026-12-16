"""Fail if the repo mentions a real client/site name or a real IP address.

Banned terms live in .privacy-terms (gitignored, one per line, # for comments), so the
list of names never gets published itself. Matching is case-insensitive, whole word.

IPv4 addresses are allowed only for 127.0.0.1, 0.0.0.0 (listen on all) and the
fictional lab range 192.168.50.0/24.

    python scripts/privacy_check.py [--root DIR] [--terms FILE]
Exit 0 = clean, 1 = hits (printed as file:line: match).
"""

import argparse
import ipaddress
import re
import subprocess
import sys
from pathlib import Path

LAB_NET = ipaddress.ip_network("192.168.50.0/24")
ALLOWED = {ipaddress.ip_address("127.0.0.1"), ipaddress.ip_address("0.0.0.0")}
IPV4 = re.compile(r"(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])")


def repo_files(root: Path) -> list[Path]:
    """Tracked files plus new files not yet committed (ignored ones excluded)."""
    out = subprocess.run(
        ["git", "-C", str(root), "ls-files", "--cached", "--others", "--exclude-standard"],
        capture_output=True, text=True, check=True,
    ).stdout
    return [root / line for line in out.splitlines() if line and (root / line).is_file()]


def load_terms(path: Path) -> list[str]:
    if not path.exists():
        print(f"warning: no banned-terms file at {path}; checking IP addresses only", file=sys.stderr)
        return []
    lines = (line.strip() for line in path.read_text(encoding="utf-8").splitlines())
    return [line for line in lines if line and not line.startswith("#")]


def bad_ip(text: str) -> bool:
    try:
        ip = ipaddress.ip_address(text)
    except ValueError:
        return False  # e.g. 999.1.1.1, a version string, not an address
    return ip not in ALLOWED and ip not in LAB_NET


def check(root: Path, terms: list[str]) -> list[str]:
    patterns = [(t, re.compile(rf"(?<!\w){re.escape(t)}(?!\w)", re.I)) for t in terms]
    hits = []
    for path in repo_files(root):
        try:
            text = path.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue  # binary file (images); screenshots are checked by eye
        rel = path.relative_to(root).as_posix()
        for line_no, line in enumerate(text.splitlines(), 1):
            for term, pattern in patterns:
                if pattern.search(line):
                    hits.append(f"{rel}:{line_no}: {term}")
            for match in IPV4.findall(line):
                if bad_ip(match):
                    hits.append(f"{rel}:{line_no}: {match}")
    return hits


def main() -> int:
    default_root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--root", type=Path, default=default_root)
    parser.add_argument("--terms", type=Path, help="banned-terms file (default: <root>/.privacy-terms)")
    args = parser.parse_args()
    root = args.root.resolve()
    hits = check(root, load_terms(args.terms or root / ".privacy-terms"))
    for hit in hits:
        print(hit)
    if hits:
        print(f"{len(hits)} privacy hit(s)", file=sys.stderr)
        return 1
    print("privacy check: clean")
    return 0


if __name__ == "__main__":
    sys.exit(main())
