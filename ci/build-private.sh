#!/usr/bin/env bash
# This entire process and all children log to a private, disposable CI file.
set -euo pipefail
umask 077
ROOT="$PWD"
SECURE="$(mktemp -d "$RUNNER_TEMP/emberdelve.XXXXXX")"
export SECURE
trap 'rm -rf "$SECURE"' EXIT
stage() { printf '%s\n' "$1" > "$RUNNER_TEMP/emberdelve-stage"; }
stage "restore existing signing secrets"
test -n "$ANDROID_KEYSTORE_BASE64"
test -n "$ANDROID_KEYSTORE_PASSWORD"
test -n "$ANDROID_KEY_ALIAS"
printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 -d > "$SECURE/upload.keystore"
printf '%s' "$ANDROID_KEYSTORE_PASSWORD" > "$SECURE/store-pass"
printf '%s' "${ANDROID_KEY_PASSWORD:-$ANDROID_KEYSTORE_PASSWORD}" > "$SECURE/key-pass"
KEY_ALIAS="$ANDROID_KEY_ALIAS"
unset ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_PASSWORD ANDROID_KEY_ALIAS
stage "check existing upload key certificate"
keytool -exportcert -keystore "$SECURE/upload.keystore" -storepass:file "$SECURE/store-pass" \
  -alias "$KEY_ALIAS" -file "$SECURE/upload-cert.der"
ACTUAL="$(openssl x509 -inform DER -in "$SECURE/upload-cert.der" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':' | tr 'A-F' 'a-f')"
test "$ACTUAL" = "$EXPECTED_CERT_SHA256"
CERT="$(openssl x509 -in ci/upload-cert.pem -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':' | tr 'A-F' 'a-f')"
test "$CERT" = "$EXPECTED_CERT_SHA256"
stage "verify and decrypt build payload"
python3 ci/payload.py assemble "$SECURE/source.cms"
# Convert the existing key temporarily; never generate or replace a signing key.
keytool -importkeystore -noprompt -srckeystore "$SECURE/upload.keystore" \
  -srcstorepass:file "$SECURE/store-pass" -srckeypass:file "$SECURE/key-pass" -srcalias "$KEY_ALIAS" \
  -destkeystore "$SECURE/upload.p12" -deststoretype PKCS12 -deststorepass:file "$SECURE/store-pass" \
  -destkeypass:file "$SECURE/store-pass"
openssl pkcs12 -in "$SECURE/upload.p12" -passin file:"$SECURE/store-pass" \
  -nocerts -nodes -out "$SECURE/upload-private.pem"
openssl cms -decrypt -binary -inform DER -in "$SECURE/source.cms" \
  -recip ci/upload-cert.pem -inkey "$SECURE/upload-private.pem" -out "$SECURE/source.zip"
openssl cms -decrypt -binary -inform DER -in payload/test-records.zip.cms \
  -recip ci/upload-cert.pem -inkey "$SECURE/upload-private.pem" -out "$SECURE/test-records.zip"
rm -f "$SECURE/upload-private.pem" "$SECURE/upload.p12" "$SECURE/source.cms"
python3 ci/payload.py extract "$SECURE/source.zip" "$SECURE/source"
# Art records that two tests read; the main payload does not carry tool/art.
unzip -q "$SECURE/test-records.zip" -d "$SECURE/source"
export EXPECTED_CODE="$(python3 -c 'import json; print(json.load(open("build.json"))["version_code"])')"
export EXPECTED_VERSION="$(python3 -c 'import json; print(json.load(open("build.json"))["version"])')"
export SOURCE_COMMIT="$(python3 -c 'import json; print(json.load(open("build.json"))["source_commit"])')"
SLUG="emberdelve-$EXPECTED_VERSION-$EXPECTED_CODE"
cd "$SECURE/source"
stage "restore Flutter dependencies"
flutter config --no-analytics
flutter pub get --enforce-lockfile
stage "Flutter analysis and tests"
flutter test --no-pub --reporter expanded test/morrow_trial_test.dart test/daily_record_test.dart test/run_history_test.dart
flutter analyze --no-pub
flutter test --no-pub
stage "configure existing release signing"
export KEY_ALIAS
python3 - <<'PY'
import os
from pathlib import Path
r = Path(os.environ["SECURE"])
def escape(value):
    return "".join("\\u%04x" % ord(c) if ord(c) > 126 else
                   {"\\": "\\\\", "\n": "\\n", "\r": "\\r", "\t": "\\t", " ": "\\ ",
                    "=": "\\=", ":": "\\:", "#": "\\#", "!": "\\!"}.get(c, c)
                   for c in value)
props = dict(storeFile=str(r / "upload.keystore"),
             storePassword=(r / "store-pass").read_text(),
             keyPassword=(r / "key-pass").read_text(), keyAlias=os.environ["KEY_ALIAS"])
Path("android/key.properties").write_text("".join(k + "=" + escape(v) + "\n" for k,v in props.items()))
PY
stage "build signed Android App Bundle"
# The source snapshot does not carry a generated Gradle wrapper. Flutter supplies it.
# Without --no-pub, Flutter rewrites the plugin list for release and leaves the test-only plugin out.
flutter build appbundle --release
mkdir -p "$SECURE/out"
cp build/app/outputs/bundle/release/app-release.aab "$SECURE/out/$SLUG.aab"
stage "validate signed AAB identity and compatibility"
python3 "$ROOT/ci/release_validate.py" "$SECURE/out/$SLUG.aab"
stage "build universal APK and verify upload certificate"
java -jar "$BUNDLETOOL" build-apks --bundle="$SECURE/out/$SLUG.aab" --output="$SECURE/game.apks" \
  --mode=universal --ks="$SECURE/upload.keystore" --ks-pass=file:"$SECURE/store-pass" \
  --key-pass=file:"$SECURE/key-pass" --ks-key-alias="$KEY_ALIAS"
unzip -p "$SECURE/game.apks" universal.apk > "$SECURE/out/$SLUG.apk"
APKSIGNER="$ANDROID_HOME/build-tools/36.1.0/apksigner"
"$APKSIGNER" verify --verbose --print-certs "$SECURE/out/$SLUG.apk" > "$SECURE/apk-cert.txt"
"$ANDROID_HOME/build-tools/36.1.0/zipalign" -c -P 16 4 "$SECURE/out/$SLUG.apk"
python3 - <<'PY'
import json, os, re
from pathlib import Path
r = Path(os.environ["SECURE"])
found = re.findall(r"Signer #\d+ certificate SHA-256 digest: ([0-9a-fA-F]+)",
                   (r / "apk-cert.txt").read_text())
assert found == [os.environ["EXPECTED_CERT_SHA256"]]
p = next((r / "out").glob("*.validation.json"))
report = json.loads(p.read_text())
report.update(apk_upload_sha256=found[0], apk_signature_verified=True,
              apk_zipalign_16kb_verified=True, source_commit=os.environ["SOURCE_COMMIT"])
p.write_text(json.dumps(report, indent=2) + "\n")
PY
stage "publish allowlisted signed deliverables"
mkdir -p "$ROOT/deliverables"
cp "$SECURE/out/$SLUG.apk" "$SECURE/out/$SLUG.aab" "$SECURE/out/$SLUG.validation.json" "$ROOT/deliverables/"
cd "$ROOT/deliverables"
sha256sum "$SLUG.apk" "$SLUG.aab" > "$SLUG.sha256"
stage "all checks passed"
