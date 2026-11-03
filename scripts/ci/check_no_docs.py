"""Reject independent docs directories in repository content."""
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]


def find_docs(root):
    root = Path(root)
    found = set()
    if (root / "docs").exists() or (root / "docs").is_symlink():
        found.add("docs/")
    result = subprocess.run(
        ["git", "-C", str(root), "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        check=True, stdout=subprocess.PIPE,
    )
    for raw in result.stdout.split(b"\0"):
        if not raw:
            continue
        name = raw.decode("utf-8", errors="surrogateescape")
        path = Path(name)
        if "docs" in path.parts and ((root / path).exists() or (root / path).is_symlink()):
            found.add(name)
    return sorted(found)


def main():
    found = find_docs(ROOT)
    if found:
        print("?????????????? docs ???", file=sys.stderr)
        for item in found:
            print("  " + item, file=sys.stderr)
        return 1
    print("?? docs ??????")
    return 0


if __name__ == "__main__":
    sys.exit(main())
