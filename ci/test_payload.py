import hashlib
import importlib.util
import io
import json
import os
from pathlib import Path
import stat
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

import check_public_tree
import payload

PIN = "a" * 64
PACKAGE = "com.tsorostudios.emberdelve"


class PayloadBoundaryTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.before = Path.cwd()
        os.chdir(self.tmp.name)
        self.env = patch.dict(os.environ, EXPECTED_PACKAGE=PACKAGE, EXPECTED_CERT_SHA256=PIN)
        self.env.start()
        self.manifest = dict(schema=1, source_commit="b"*40, package=PACKAGE,
                             version="0.202.0", version_code=226, upload_cert_sha256=PIN,
                             parts=[dict(file="source.zip.cms.part-000", bytes=15,
                                         sha256=hashlib.sha256(b"FAKE CIPHERTEXT").hexdigest())],
                             encrypted_sha256=hashlib.sha256(b"FAKE CIPHERTEXT").hexdigest())
        self.save()

    def save(self):
        Path("build.json").write_text(json.dumps(self.manifest))

    def tearDown(self):
        self.env.stop()
        os.chdir(self.before)
        self.tmp.cleanup()

    def fixture(self, extra=None, symlink=False, version="0.202.0+226"):
        with zipfile.ZipFile("fixture.zip", "w") as z:
            for name in payload.REQUIRED:
                value = "FAKE"
                if name == "pubspec.yaml":
                    value = "version: " + version + "\n"
                if name == "android/app/build.gradle.kts":
                    value = 'applicationId = "' + PACKAGE + '"'
                z.writestr(name, value)
            if extra:
                info = zipfile.ZipInfo(extra)
                if symlink:
                    info.external_attr = (stat.S_IFLNK | 0o777) << 16
                z.writestr(info, "FAKE")

    def test_valid_archive(self):
        self.fixture("assets/fake.png")
        payload.extract("fixture.zip", "out")
        self.assertTrue(Path("out/lib/main.dart").is_file())

    def test_only_required_visual_tool_is_allowed(self):
        self.assertTrue(payload.source_path("tool/codex_visual_test.dart"))
        self.assertFalse(payload.source_path("tool/private.md"))
        self.fixture("tool/codex_visual_test.dart")
        payload.extract("fixture.zip", "out")
        self.assertTrue(Path("out/tool/codex_visual_test.dart").is_file())

    def test_private_and_unsafe_paths_rejected(self):
        for i, name in enumerate(("docs/private.md", "HANDOFF.md", "store/listing.md",
                                   "android/key.properties", "android/app/src/key.jks",
                                   "../escape", "/absolute", "lib/../escape", "lib\\escape",
                                   "lib//main.dart", "lib/./main.dart")):
            with self.subTest(name=name):
                self.fixture(name)
                with self.assertRaises(AssertionError):
                    payload.extract("fixture.zip", "bad" + str(i))

    def test_symlink_rejected(self):
        self.fixture("lib/link.dart", symlink=True)
        with self.assertRaises(AssertionError):
            payload.extract("fixture.zip", "bad")

    def test_wrong_version_rejected(self):
        self.fixture(version="0.202.0+227")
        with self.assertRaises(AssertionError):
            payload.extract("fixture.zip", "bad")

    def test_chunk_integrity(self):
        Path("payload").mkdir()
        p = Path("payload/source.zip.cms.part-000")
        p.write_bytes(b"FAKE CIPHERTEXT")
        payload.assemble("combined")
        self.assertEqual(Path("combined").read_bytes(), b"FAKE CIPHERTEXT")
        p.write_bytes(b"CHANGED")
        with self.assertRaises(AssertionError):
            payload.assemble("bad")

    def test_metadata_pin_and_identity(self):
        for key, value in (("package", "other.package"), ("upload_cert_sha256", "c"*64),
                           ("version_code", 225), ("source_commit", "../bad")):
            with self.subTest(key=key):
                before = self.manifest[key]
                self.manifest[key] = value
                self.save()
                with self.assertRaises(AssertionError):
                    payload.metadata()
                self.manifest[key] = before

    def test_public_tree_allowlist(self):
        for name in ("lib/main.dart", "docs/private.md", "HANDOFF.md",
                     "payload/plain.zip", "ci/secret.key", "ci/unknown.py"):
            self.assertFalse(check_public_tree.allowed(name))
        self.assertTrue(check_public_tree.allowed("payload/source.zip.cms.part-001"))


class SmokeBoundaryTests(unittest.TestCase):
    def test_smoke_accepts_live_app_and_rejects_missing_pid_or_crash(self):
        script = Path(__file__).with_name("smoke-private.sh").resolve()
        for mode in ("okay", "missing-pid", "crash"):
            with self.subTest(mode=mode), tempfile.TemporaryDirectory() as tmp:
                root = Path(tmp)
                (root / "deliverables").mkdir()
                (root / "deliverables/fake.apk").write_bytes(b"FAKE")
                report = root / "deliverables/fake.validation.json"
                report.write_text("{}")
                adb = root / "adb"
                adb.write_text(
                    '#!/bin/sh\n'
                    'case "$*" in\n'
                    '  "shell pidof "*) test "$MOCK_MODE" = missing-pid || echo 1234;;\n'
                    '  "logcat -d -b crash") test "$MOCK_MODE" != crash || echo "FATAL EXCEPTION";;\n'
                    'esac\nexit 0\n')
                adb.chmod(0o755)
                sleep = root / "sleep"
                sleep.write_text("#!/bin/sh\nexit 0\n")
                sleep.chmod(0o755)
                env = dict(os.environ, PATH=tmp + ":" + os.environ["PATH"],
                           MOCK_MODE=mode, RUNNER_TEMP=tmp)
                result = subprocess.run(["bash", str(script)], cwd=tmp, env=env,
                                        capture_output=True)
                self.assertEqual(result.returncode == 0, mode == "okay")
                if mode == "okay":
                    self.assertTrue(json.loads(report.read_text())["emulator_smoke"]["launched"])


class ReleaseValidationTests(unittest.TestCase):
    def test_billing8_permission_and_version_are_required(self):
        script = Path(__file__).with_name("release_validate.py").resolve()
        for billing, permission, version, okay in (
                ("8.0.0", True, "0.202.0", True),
                ("7.1.1", True, "0.202.0", False),
                ("8.0.0", False, "0.202.0", False),
                ("8.0.0", True, "0.201.0", False)):
            with self.subTest(billing=billing, permission=permission, version=version):
                with tempfile.TemporaryDirectory() as tmp:
                    root = Path(tmp)
                    with zipfile.ZipFile(root / "fake.aab", "w"):
                        pass
                    xml = (
                        '<manifest xmlns:android="http://schemas.android.com/apk/res/android" '
                        f'package="{PACKAGE}" android:versionCode="226" android:versionName="{version}">'
                        '<uses-sdk android:minSdkVersion="24" android:targetSdkVersion="36"/>'
                        + ('<uses-permission android:name="com.android.vending.BILLING"/>' if permission else '')
                        + '<application><meta-data android:name="com.google.android.play.billingclient.version" '
                        f'android:value="{billing}"/></application></manifest>')
                    (root / "manifest.xml").write_text(xml)
                    for name, body in (
                            ("java", 'case "$*" in *"dump manifest"*) cat "$FIXTURE/manifest.xml";; esac\n'),
                            ("jarsigner", 'echo "jar verified."\n'),
                            ("keytool", 'echo "SHA256: ' + PIN + '"\n')):
                        p = root / name
                        p.write_text("#!/bin/sh\n" + body)
                        p.chmod(0o755)
                    env = dict(os.environ, PATH=tmp + ":" + os.environ["PATH"], FIXTURE=tmp,
                               BUNDLETOOL="fake.jar", EXPECTED_PACKAGE=PACKAGE,
                               EXPECTED_CERT_SHA256=PIN, EXPECTED_CODE="226",
                               EXPECTED_VERSION="0.202.0", EXPECTED_ABIS="")
                    result = subprocess.run(["python3", str(script), str(root / "fake.aab")],
                                            cwd=tmp, env=env, capture_output=True)
                    self.assertEqual(result.returncode == 0, okay)


if __name__ == "__main__":
    unittest.main()
