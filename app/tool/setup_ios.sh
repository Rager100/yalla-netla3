#!/bin/bash
# Prepare the iOS project for building/uploading from Xcode on a Mac.
# Usage (from the app/ folder):  bash tool/setup_ios.sh
set -e
cd "$(dirname "$0")/.."
BUNDLE_ID="${1:-app.yallanetla3.ios}"

flutter pub get
flutter create . --platforms=ios --project-name yalla_netla3 --org app.yallanetla3
rm -f test/widget_test.dart

# Bundle ID registered in App Store Connect
sed -i '' "s/PRODUCT_BUNDLE_IDENTIFIER = app\.yallanetla3\.yallaNetla3/PRODUCT_BUNDLE_IDENTIFIER = $BUNDLE_ID/g" ios/Runner.xcodeproj/project.pbxproj

# Name under the icon + permission texts Apple requires for photo/video upload
P=ios/Runner/Info.plist
pb() { /usr/libexec/PlistBuddy -c "Add :$1 $2 $3" "$P" 2>/dev/null || /usr/libexec/PlistBuddy -c "Set :$1 $3" "$P"; }
pb CFBundleDisplayName string "يلا نطلع"
pb NSPhotoLibraryUsageDescription string "حتى ترفع صور وفيديو بتقييماتك."
pb NSCameraUsageDescription string "حتى تصوّر المكان وترفعه ويا تقييمك."
pb NSMicrophoneUsageDescription string "لتسجيل صوت الفيديو اللي ترفعه ويا تقييمك."
pb ITSAppUsesNonExemptEncryption bool false

(cd ios && pod install)
echo ""
echo "✓ جاهز. افتح: open ios/Runner.xcworkspace"
