#!/bin/bash
# Prepare the iOS project for building/uploading from Xcode on a Mac.
# Usage (from the app/ folder):  bash tool/setup_ios.sh [bundle-id]
set -e
cd "$(dirname "$0")/.."
BUNDLE_ID="${1:-app.yallanetla3.ios}"

flutter pub get
flutter create . --platforms=ios --project-name yalla_netla3 --org app.yallanetla3
rm -f test/widget_test.dart

# Bundle ID registered in App Store Connect
sed -i '' "s/PRODUCT_BUNDLE_IDENTIFIER = app\.yallanetla3\.yallaNetla3/PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID/g" ios/Runner.xcodeproj/project.pbxproj

# Liquid Glass controls (cupertino_native_better) need iOS 15 or later.
perl -pi -e 's/IPHONEOS_DEPLOYMENT_TARGET = (?:[0-9]|1[0-4])\.[0-9]+;/IPHONEOS_DEPLOYMENT_TARGET = 15.0;/g' ios/Runner.xcodeproj/project.pbxproj
if [ -f ios/Podfile ]; then sed -i '' "s/^# *platform :ios, .*/platform :ios, '15.0'/" ios/Podfile; fi

# Name under the icon + the permission texts Apple requires
P=ios/Runner/Info.plist
pb() { /usr/libexec/PlistBuddy -c "Add :$1 $2 $3" "$P" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :$1 $3" "$P"; }
pb CFBundleDisplayName string "يلا نطلع"
pb NSPhotoLibraryUsageDescription string "حتى ترفع صور وفيديو بتقييماتك."
pb NSCameraUsageDescription string "حتى تصوّر المكان ويا تقييمك، وحتى صاحب المكان يمسح أكواد العروض."
pb NSMicrophoneUsageDescription string "لتسجيل صوت الفيديو اللي ترفعه ويا تقييمك."
pb NSLocationWhenInUseUsageDescription string "حتى نوريك موقعك والأماكن القريبة منك على الخريطة."
pb ITSAppUsesNonExemptEncryption bool false
pb FlutterDeepLinkingEnabled bool true

# Links like yallanetla3://app/place/<id> open that place
if ! /usr/libexec/PlistBuddy -c "Print :CFBundleURLTypes" "$P" >/dev/null 2>&1; then
  /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes array" "$P"
  /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0 dict" "$P"
  /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLName string $BUNDLE_ID" "$P"
  /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes array" "$P"
  /usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:0:CFBundleURLSchemes:0 string yallanetla3" "$P"
fi

# Sign in with Apple: the entitlement file, wired into the Runner target only.
ENT=ios/Runner/Runner.entitlements
if [ ! -f "$ENT" ]; then
  cat > "$ENT" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>com.apple.developer.applesignin</key>
	<array>
		<string>Default</string>
	</array>
</dict>
</plist>
PLIST
fi
PBX=ios/Runner.xcodeproj/project.pbxproj
if ! grep -q "CODE_SIGN_ENTITLEMENTS" "$PBX"; then
  BUNDLE_ID="$BUNDLE_ID" perl -pi -e 's/^(\s*)(PRODUCT_BUNDLE_IDENTIFIER = \Q$ENV{BUNDLE_ID}\E;)$/$1$2\n$1CODE_SIGN_ENTITLEMENTS = Runner\/Runner.entitlements;/' "$PBX"
fi

# App icon: draw it once at 1024 px, then fill every size the icon set lists.
# The App Store rejects icons with an alpha channel, so flatten through JPEG.
ICONSET=ios/Runner/Assets.xcassets/AppIcon.appiconset
if [ -d "$ICONSET" ]; then
  TMP=$(mktemp -d)
  swift tool/make_icon.swift "$TMP/icon.png" 1024
  sips -s format jpeg "$TMP/icon.png" --out "$TMP/icon.jpg" >/dev/null
  for f in "$ICONSET"/*.png; do
    px=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
    sips -s format png -z "$px" "$px" "$TMP/icon.jpg" --out "$f" >/dev/null
  done
  rm -rf "$TMP"
fi

# Launch screen: the pin alone on the system background (white, or black in dark mode).
LAUNCH=ios/Runner/Assets.xcassets/LaunchImage.imageset
BOARD=ios/Runner/Base.lproj/LaunchScreen.storyboard
if [ -d "$LAUNCH" ] && [ -f "$BOARD" ]; then
  TMP=$(mktemp -d)
  swift tool/make_icon.swift "$TMP/mark.png" 360 mark
  sips -z 360 360 "$TMP/mark.png" --out "$LAUNCH/LaunchImage@3x.png" >/dev/null
  sips -z 240 240 "$TMP/mark.png" --out "$LAUNCH/LaunchImage@2x.png" >/dev/null
  sips -z 120 120 "$TMP/mark.png" --out "$LAUNCH/LaunchImage.png" >/dev/null
  rm -rf "$TMP"
  if ! grep -q 'systemColor="systemBackgroundColor"' "$BOARD"; then
    perl -0pi -e 's|<color key="backgroundColor" red="1" green="1" blue="1" alpha="1" colorSpace="custom" customColorSpace="sRGB"/>|<color key="backgroundColor" systemColor="systemBackgroundColor"/>|; s|</resources>|    <systemColor name="systemBackgroundColor">\n            <color white="1" alpha="1" colorSpace="custom" customColorSpace="genericGamma22GrayColorSpace"/>\n        </systemColor>\n    </resources>|' "$BOARD"
  fi
fi

# CocoaPods only when the project still uses it (Swift Package Manager needs nothing here)
if [ -f ios/Podfile ] && command -v pod >/dev/null 2>&1; then
  (cd ios && pod install)
fi

echo ""
echo "✓ جاهز. افتح: open ios/Runner.xcworkspace"
