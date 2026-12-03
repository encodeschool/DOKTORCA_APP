# One-time setup of the Flutter app on Windows (PowerShell). Run from the project root: .\scripts\setup_mobile.ps1
$ErrorActionPreference = "Stop"
Set-Location "$PSScriptRoot\..\apps\mobile"

flutter create . --org uz.salomat --project-name salomat --platforms=android,ios
Remove-Item -Force -ErrorAction SilentlyContinue test\widget_test.dart
flutter pub get

$manifest = "android\app\src\main\AndroidManifest.xml"
$text = Get-Content $manifest -Raw
if ($text -notmatch "ACCESS_FINE_LOCATION") {
  $perms = @"
    <uses-permission android:name="android.permission.INTERNET"/>
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>
    <queries><intent><action android:name="android.intent.action.VIEW"/><data android:scheme="tel"/></intent></queries>
    <application android:usesCleartextTraffic="true"
"@
  # DEVELOPMENT ONLY: cleartext allows http://10.0.2.2:8080. Remove it when you use https.
  $text = $text -replace "<application", ($perms.TrimEnd() -replace "`r?`n", "`n")
  Set-Content $manifest $text
}

dart run flutter_launcher_icons
Write-Host "Done. Start the backend, then run: flutter run --dart-define=API_URL=http://10.0.2.2:8080/api/v1"
