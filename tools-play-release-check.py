"""Produce an unsigned candidate and verify its Android manifest and native libraries."""
import re
import struct
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

path, bundletool = map(Path, sys.argv[1:])
temporary = path.with_suffix(".unsigned")
with zipfile.ZipFile(path) as src, zipfile.ZipFile(temporary, "w") as dst:
    for item in src.infolist():
        if re.fullmatch(r"META-INF/(MANIFEST\.MF|[^/]+\.(SF|RSA|DSA|EC))", item.filename, re.I):
            continue
        dst.writestr(item, src.read(item))
temporary.replace(path)

def bundle(*args):
    proc = subprocess.run(["java", "-jar", str(bundletool), *args, f"--bundle={path}"],
                          text=True, capture_output=True)
    if proc.returncode:
        raise RuntimeError(proc.stderr)
    return proc.stdout

def load_alignments(data):
    assert data.startswith(b"\x7fELF") and data[4:6] == b"\x02\x01"
    offset = struct.unpack_from("<Q", data, 32)[0]
    size, count = struct.unpack_from("<HH", data, 54)
    return [struct.unpack_from("<Q", data, i + 48)[0] for i in range(offset, offset + size * count, size)
            if struct.unpack_from("<I", data, i)[0] == 1]

bundle("validate")
manifest = ET.fromstring(bundle("dump", "manifest", "--module=base"))
config = bundle("dump", "config")
ns = "{http://schemas.android.com/apk/res/android}"
package = manifest.get("package")
assert package in {"com.tsoro.pyregrove.wintertrain", "com.fpsarena.aftermath",
                   "com.borderlinerich.game", "com.tsorostudios.emberdelve"}, package
api = int(manifest.find("uses-sdk").get(ns + "targetSdkVersion"))
assert api >= 36, api
assert manifest.find("application").get(ns + "debuggable", "false") != "true"
report = [f"Unsigned Google Play candidate: {path.name}", f"Package: {package}",
          f"Version: {manifest.get(ns + 'versionName')} ({manifest.get(ns + 'versionCode')})",
          f"Target SDK: {api}", "bundletool validate: passed", "Permissions:"]
report += [f"  {x.get(ns + 'name')}" for x in manifest.findall("uses-permission")]
failures = []
with zipfile.ZipFile(path) as z:
    native = [i for i in z.infolist() if re.search(r"/lib/(arm64-v8a|x86_64)/.*\.so$", i.filename)]
    for i in native:
        align = load_alignments(z.read(i))
        report.append(f"  {i.filename}: ELF LOAD alignment {min(align)}")
        if not align or min(align) < 16384:
            failures.append(i.filename)
    if native:
        report.append("Native ZIP page alignment: " + ("16 KiB" if "PAGE_ALIGNMENT_16K" in config else "16 KiB setting absent"))
        if "PAGE_ALIGNMENT_16K" not in config and any(i.compress_type == zipfile.ZIP_STORED for i in native):
            failures.append("BundleConfig does not request 16 KiB alignment for uncompressed native libraries")
    else:
        report.append("Native 64-bit libraries: none")
report.append("16 KiB static checks: " + ("failed (" + ", ".join(failures) + ")" if failures else "passed"))
text = "\n".join(report) + "\n"
path.with_name("validation.txt").write_text(text, encoding="utf-8")
print(text)
if failures:
    sys.exit(1)
