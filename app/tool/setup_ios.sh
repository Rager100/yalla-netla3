#!/bin/bash
# Prepare the iOS project for building/uploading from Xcode on a Mac.
# Usage (from the app/ folder):  bash tool/setup_ios.sh [bundle-id]
set -e
cd "$(dirname "$0")/.."
BUNDLE_ID="${1:-app.yallanetla3.ios}"

# Exclude the unused Always authorization path when SwiftPM resolves geolocator.
export BYPASS_PERMISSION_LOCATION_ALWAYS=1
flutter pub get
flutter create . --platforms=ios --project-name yalla_netla3 --org app.yallanetla3
rm -f test/widget_test.dart

# Bundle ID registered in App Store Connect
sed -i '' "s/PRODUCT_BUNDLE_IDENTIFIER = app\.yallanetla3\.yallaNetla3/PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID/g" ios/Runner.xcodeproj/project.pbxproj

# Liquid Glass controls (cupertino_native_better) need iOS 15 or later.
perl -pi -e 's/IPHONEOS_DEPLOYMENT_TARGET = (?:[0-9]|1[0-4])\.[0-9]+;/IPHONEOS_DEPLOYMENT_TARGET = 15.0;/g' ios/Runner.xcodeproj/project.pbxproj
if [ -f ios/Podfile ]; then sed -i '' "s/^# *platform :ios, .*/platform :ios, '15.0'/" ios/Podfile; fi

# iPhone only (no iPad build, so no iPad screenshots are required).
perl -pi -e 's/TARGETED_DEVICE_FAMILY = "1,2";/TARGETED_DEVICE_FAMILY = 1;/g' ios/Runner.xcodeproj/project.pbxproj

# Name under the icon + the permission texts Apple requires
P=ios/Runner/Info.plist
pb() { /usr/libexec/PlistBuddy -c "Add :$1 $2 $3" "$P" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :$1 $3" "$P"; }
pb CFBundleDisplayName string "اوتلي | outly"
pb NSPhotoLibraryUsageDescription string "حتى تضيف صور لمكانك أو ترفق صور وفيديو بتقييماتك."
pb NSCameraUsageDescription string "حتى تصوّر المكان ويا تقييمك، وحتى صاحب المكان يمسح أكواد العروض."
pb NSMicrophoneUsageDescription string "لتسجيل صوت الفيديو اللي ترفعه ويا تقييمك."
# Xcode launched separately may resolve Swift packages without the shell flag.
# Keep WhenInUse present: geolocator prioritizes it over the Always fallback.
location_reason="نستخدم موقعك عند طلبك لعرض مكانك على الخريطة وحساب المسافة إلى الأماكن القريبة أثناء استخدام التطبيق فقط. لا نتتبّع موقعك في الخلفية."
pb NSLocationWhenInUseUsageDescription string "$location_reason"
pb NSLocationAlwaysAndWhenInUseUsageDescription string "$location_reason"
for key in NSLocationWhenInUseUsageDescription NSLocationAlwaysAndWhenInUseUsageDescription; do
  test -n "$(/usr/libexec/PlistBuddy -c "Print :$key" "$P")"
done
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

# Use the committed opaque RGB master for every size, including App Store.
ICONSET=ios/Runner/Assets.xcassets/AppIcon.appiconset
test -f "$ICONSET/Contents.json"
for f in "$ICONSET"/*.png; do
  px=$(sips -g pixelWidth "$f" | awk '/pixelWidth/ {print $2}')
  sips -s format png -z "$px" "$px" tool/icons/icon-1024.png --out "$f" >/dev/null
done

# Launch screen: same artwork with rounded corners.
LAUNCH=ios/Runner/Assets.xcassets/LaunchImage.imageset
BOARD=ios/Runner/Base.lproj/LaunchScreen.storyboard
if [ -d "$LAUNCH" ] && [ -f "$BOARD" ]; then
  sips -z 360 360 tool/icons/launch.png --out "$LAUNCH/LaunchImage@3x.png" >/dev/null
  sips -z 240 240 tool/icons/launch.png --out "$LAUNCH/LaunchImage@2x.png" >/dev/null
  sips -z 120 120 tool/icons/launch.png --out "$LAUNCH/LaunchImage.png" >/dev/null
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
