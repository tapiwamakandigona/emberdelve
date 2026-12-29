#!/usr/bin/env python3
"""Fail before loading secrets if the public tracked tree is not build-only."""
from pathlib import Path
import re
import subprocess

FIXED = {
    ".github/workflows/verified-play-candidate.yml", ".gitignore", "README.md", "build.json",
    "ci/upload-cert.pem", "ci/build-private.sh", "ci/payload.py", "ci/test_payload.py",
    "ci/check_public_tree.py", "ci/release_validate.py", "ci/smoke-private.sh", "ci/transfer-cert.pem",
    "payload/test-records.zip.cms",
}


def allowed(name):
    return name in FIXED or bool(re.fullmatch(r"payload/source\.zip\.cms\.part-\d{3}", name))


if __name__ == "__main__":
    files = subprocess.check_output(["git", "ls-files", "-z"]).decode().split("\0")
    for name in filter(None, files):
        assert allowed(name), "Unexpected tracked path; review privately before pushing"
        assert not Path(name).is_symlink(), "Symlinks are not allowed"
    print("PASS: builder files and ciphertext only")
