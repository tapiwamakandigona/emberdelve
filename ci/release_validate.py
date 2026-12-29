"""Validate final signed AAB identity, compatibility and 16 KB native alignment."""
import json
import os
from pathlib import Path
import re
import struct
import subprocess as s
import sys
import xml.etree.ElementTree as ET
import zipfile

path = Path(sys.argv[1])
def command(*args):
    return s.check_output(list(map(str, args)), text=True, stderr=s.STDOUT)

def bundle(*args):
    return command('java', '-jar', os.environ['BUNDLETOOL'], *args, '--bundle='+str(path))

bundle('validate')
verification = command('jarsigner', '-J-Duser.language=en', '-verify', str(path))
assert 'jar verified.' in verification, verification
assert 'unsigned entries' not in verification.lower(), verification
cert = command('keytool', '-J-Duser.language=en', '-printcert', '-jarfile', str(path))
fingerprints = re.findall(r'SHA256:\s*([0-9A-Fa-f:]+)', cert)
assert len(fingerprints) == 1, 'Unexpected signer certificate chain; manual review required'
fingerprint = fingerprints[0].replace(':', '').lower()
assert fingerprint == os.environ['EXPECTED_CERT_SHA256'].lower(), 'Wrong upload certificate'
xml = bundle('dump', 'manifest', '--module=base')
manifest = ET.fromstring(xml)
ns = '{http://schemas.android.com/apk/res/android}'
assert manifest.get('package') == os.environ['EXPECTED_PACKAGE'], 'Wrong package'
assert int(manifest.get(ns+'versionCode')) == int(os.environ['EXPECTED_CODE'])
assert manifest.get(ns+'versionName') == os.environ['EXPECTED_VERSION']
assert any(x.get(ns+'name') == 'com.android.vending.BILLING'
           for x in manifest.findall('uses-permission')), 'Missing Play Billing permission'
sdk = manifest.find('uses-sdk')
assert int(sdk.get(ns+'minSdkVersion')) <= 24, 'Minimum SDK exceeds Android 7'
assert int(sdk.get(ns+'targetSdkVersion')) >= 36
assert manifest.find('application').get(ns+'debuggable', 'false') != 'true'
billing = [x.get(ns+'value') for x in manifest.find('application').findall('meta-data')
           if x.get(ns+'name') == 'com.google.android.play.billingclient.version']
assert len(billing) == 1 and re.fullmatch(r'\d+\.\d+\.\d+', billing[0]), 'Missing Billing version'
assert int(billing[0].split('.')[0]) >= 8, 'Google Play Billing Library 8+ required'
features = [dict(x.attrib) for x in manifest.findall('uses-feature')]
for feature in manifest.findall('uses-feature'):
    if 'vulkan' in feature.get(ns+'name', '').lower():
        assert feature.get(ns+'required', 'true') == 'false', 'Vulkan is required'
config = bundle('dump', 'config')
alignments = {}
with zipfile.ZipFile(path) as archive:
    natives = [n for n in archive.namelist() if re.search(r'/lib/[^/]+/[^/]+\.so$', n)]
    abis = sorted({n.split('/lib/')[1].split('/')[0] for n in natives})
    expected = set(filter(None, os.environ.get('EXPECTED_ABIS', '').split(',')))
    assert expected <= set(abis), 'Missing ABIs: '+str(expected-set(abis))
    if not expected:
        assert not natives, 'Unexpected native architecture restrictions'
    for name in natives:
        if not any('/lib/'+abi+'/' in name for abi in ('arm64-v8a', 'x86_64')):
            continue
        data = archive.read(name)
        assert data[:6] == b'\x7fELF\x02\x01', name
        offset = struct.unpack_from('<Q', data, 32)[0]
        size, count = struct.unpack_from('<HH', data, 54)
        segments = [(struct.unpack_from('<Q', data, i+8)[0],
                     struct.unpack_from('<Q', data, i+16)[0],
                     struct.unpack_from('<Q', data, i+48)[0])
                    for i in range(offset, offset+size*count, size)
                    if struct.unpack_from('<I', data, i)[0] == 1]
        assert segments and all(a >= 16384 and (v-o) % 16384 == 0 for o,v,a in segments), name
        alignments[name] = min(a for _,_,a in segments)
    if alignments:
        assert 'PAGE_ALIGNMENT_16K' in config, 'Bundle configuration is not 16 KB aligned'
report = dict(bundle=path.name, package=manifest.get('package'),
              version=manifest.get(ns+'versionName'), code=int(manifest.get(ns+'versionCode')),
              min_sdk=int(sdk.get(ns+'minSdkVersion')), target_sdk=int(sdk.get(ns+'targetSdkVersion')),
              abis=abis, upload_sha256=fingerprint, required_features=features,
              native_16kb_alignments=alignments, signature_verified=True,
              bundletool_validated=True,
              play_billing_version=billing[0],
              physical_devices_tested=False, play_catalogue_comparison_pending=True)
path.with_suffix('.validation.json').write_text(json.dumps(report, indent=2)+'\n')
path.with_suffix('.manifest.xml').write_text(xml)
print(json.dumps(report, indent=2))
