import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECKER = ROOT / "scripts" / "privacy_check.py"
# Built from parts so this file never contains the banned term itself.
FAKE_CLIENT = "Example" + "ClientCo"
OUTSIDE_IP = ".".join(["10", "1", "2", "3"])
PUBLIC_IP = ".".join(["8"] * 4)


def run_checker(root: Path, terms: Path) -> subprocess.CompletedProcess:
    return subprocess.run(
        [sys.executable, str(CHECKER), "--root", str(root), "--terms", str(terms)],
        capture_output=True, text=True,
    )


def make_repo(tmp_path: Path, files: dict[str, str]) -> Path:
    repo = tmp_path / "repo"
    repo.mkdir()
    subprocess.run(["git", "init", "-q", str(repo)], check=True)
    for name, text in files.items():
        (repo / name).write_text(text)
    return repo


def test_no_banned_terms_or_ips(tmp_path):
    terms = tmp_path / "terms"
    terms.write_text(FAKE_CLIENT + "\n")
    result = run_checker(ROOT, terms)
    assert result.returncode == 0, result.stdout + result.stderr


def test_flags_ip_outside_lab_range(tmp_path):
    repo = make_repo(tmp_path, {"notes.txt": f"ok 192.168.50.10\nproj at {OUTSIDE_IP}\n"})
    terms = tmp_path / "terms"
    terms.write_text("")
    result = run_checker(repo, terms)
    assert result.returncode == 1
    assert f"notes.txt:2: {OUTSIDE_IP}" in result.stdout
    assert "192.168.50.10" not in result.stdout


def test_flags_banned_term_case_insensitive_whole_word(tmp_path):
    repo = make_repo(tmp_path, {"a.md": f"Built for {FAKE_CLIENT.lower()}.\n", "b.md": f"{FAKE_CLIENT}s plural is fine\n"})
    terms = tmp_path / "terms"
    terms.write_text(f"# comment\n{FAKE_CLIENT}\n\n")
    result = run_checker(repo, terms)
    assert result.returncode == 1
    assert f"a.md:1: {FAKE_CLIENT}" in result.stdout
    assert "b.md" not in result.stdout


def test_allowed_addresses_pass(tmp_path):
    repo = make_repo(tmp_path, {"c.txt": "127.0.0.1 0.0.0.0 192.168.50.255 jsonrpc 2.0 v1.2.3\n"})
    terms = tmp_path / "terms"
    terms.write_text("")
    assert run_checker(repo, terms).returncode == 0


def test_missing_terms_file_warns_but_still_checks_ips(tmp_path):
    repo = make_repo(tmp_path, {"d.txt": PUBLIC_IP + "\n"})
    result = run_checker(repo, tmp_path / "nope")
    assert result.returncode == 1
    assert "no banned-terms file" in result.stderr
