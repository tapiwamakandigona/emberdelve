#!/usr/bin/env python3
"""Validate ciphertext and safely unpack only Flutter build inputs."""
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import zipfile

FILES = {"pubspec.yaml", "pubspec.lock", "analysis_options.yaml", "CREDITS.md", ".metadata",
         "tool/codex_visual_test.dart"}
ROOTS = {"lib", "assets", "test"}
ANDROID_FILES = {
    "android/build.gradle.kts", "android/settings.gradle.kts", "android/gradle.properties",
    "android/gradle/wrapper/gradle-wrapper.properties", "android/app/build.gradle.kts",
    "android/app/proguard-rules.pro", "android/app/google-services.json",
}
REQUIRED = {"pubspec.yaml", "pubspec.lock", "lib/main.dart",
            "android/app/build.gradle.kts", "android/settings.gradle.kts"}


def source_path(path):
    p = PurePosixPath(path)
    if p.is_absolute() or ".." in p.parts or "\\" in path or path != p.as_posix():
        return False
    if p.suffix.lower() in {".keystore", ".jks", ".p12", ".pem", ".key"}:
        return False
    return (path in FILES | ANDROID_FILES
            or (len(p.parts) > 1 and p.parts[0] in ROOTS)
            or path.startswith("android/app/src/"))


def metadata():
    value = json.loads(Path("build.json").read_text())
    assert value["schema"] == 1
    assert re.fullmatch("[0-9a-f]{40}", value["source_commit"])
    assert value["package"] == os.environ["EXPECTED_PACKAGE"]
    assert value["upload_cert_sha256"] == os.environ["EXPECTED_CERT_SHA256"]
    assert type(value["version_code"]) is int and value["version_code"] > 225
    assert re.fullmatch(r"\d+\.\d+\.\d+", value["version"])
    assert value["parts"] and len(value["parts"]) < 100
    return value


def assemble(destination):
    value = metadata()
    digest = hashlib.sha256()
    with Path(destination).open("wb") as out:
        for index, item in enumerate(value["parts"]):
            assert item["file"] == f"source.zip.cms.part-{index:03d}"
            data = (Path("payload") / item["file"]).read_bytes()
            assert 0 < len(data) == item["bytes"] <= 24 * 1024 * 1024
            assert hashlib.sha256(data).hexdigest() == item["sha256"]
            digest.update(data)
            out.write(data)
    assert digest.hexdigest() == value["encrypted_sha256"]


def extract(source, destination):
    value = metadata()
    root = Path(destination)
    root.mkdir(parents=True, exist_ok=False)
    total = 0
    with zipfile.ZipFile(source) as z:
        seen = set()
        for item in z.infolist():
            name = item.filename
            assert source_path(name) and name not in seen
            seen.add(name)
            mode = item.external_attr >> 16
            assert stat.S_IFMT(mode) in (0, stat.S_IFREG) and not item.is_dir()
            total += item.file_size
            assert total < 2 * 1024**3 and item.file_size < 256 * 1024**2
            target = root.joinpath(*PurePosixPath(name).parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(z.read(item))
            target.chmod(0o700 if mode & 0o111 else 0o600)
    assert REQUIRED <= seen
    found = re.findall(r"^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$",
                       (root / "pubspec.yaml").read_text(), re.M)
    assert found == [(value["version"], str(value["version_code"]))]
    gradle = (root / "android/app/build.gradle.kts").read_text()
    assert re.findall(r'applicationId\s*=\s*"([^"]+)"', gradle) == [value["package"]]


if __name__ == "__main__":
    {"assemble": assemble, "extract": extract}[sys.argv[1]](*sys.argv[2:])
