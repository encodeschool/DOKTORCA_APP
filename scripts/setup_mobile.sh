#!/usr/bin/env bash
# One-time setup of the Flutter app: creates android/ios folders, adds permissions, installs packages, applies the logo.
set -euo pipefail
cd "$(dirname "$0")/../apps/mobile"

flutter create . --org uz.salomat --project-name salomat --platforms=android,ios
rm -f test/widget_test.dart            # the generated sample test does not match this app
flutter pub get

python3 - <<'PY'
import pathlib, plistlib, re
manifest = pathlib.Path("android/app/src/main/AndroidManifest.xml")
text = manifest.read_text()
if "ACCESS_FINE_LOCATION" not in text:
    perms = ('    <uses-permission android:name="android.permission.INTERNET"/>\n'
             '    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n'
             '    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>\n'
             '    <queries><intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent></queries>\n')
    text = text.replace("<application", perms + "    <application", 1)
    # DEVELOPMENT ONLY: allows http://10.0.2.2:8080. Remove this attribute when you use https in production.
    text = re.sub(r"<application", '<application android:usesCleartextTraffic="true"', text, count=1)
    manifest.write_text(text)
plist = pathlib.Path("ios/Runner/Info.plist")
if plist.exists():
    data = plistlib.loads(plist.read_bytes())
    data["NSLocationWhenInUseUsageDescription"] = "We use your location to find doctors and clinics near you."
    data["LSApplicationQueriesSchemes"] = ["tel"]
    plist.write_bytes(plistlib.dumps(data))
print("Platform files patched.")
PY

dart run flutter_launcher_icons
echo "Done. Start the backend, then run:  flutter run --dart-define=API_URL=http://10.0.2.2:8080/api/v1"
