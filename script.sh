#!/bin/bash
# Creates the Rasti Xcode project in ~/Documents/apps/rasti, builds it for the
# iPhone and iPad simulators, runs the tests, and launches the app.
set -euo pipefail

APPS="$HOME/Documents/apps"
PROJ="$APPS/rasti"
mkdir -p "$PROJ"
cd "$PROJ"
mkdir -p build-logs

echo "== 1. Checking Xcode"
xcodebuild -version
case "$(xcodebuild -version | head -1)" in
  *"Xcode 26."*) ;;
  *) echo "Expected Xcode 26.x. Stopping."; exit 1 ;;
esac

echo "== 2. Checking the source bundle"
if [ ! -f rasti-m1.zip ]; then
  echo "rasti-m1.zip is missing from $PROJ. Stopping."
  exit 1
fi

echo "== 3. Installing XcodeGen (generates the .xcodeproj file)"
if ! command -v xcodegen >/dev/null 2>&1; then
  if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew is missing. Install it from https://brew.sh, then run this script again."
    exit 1
  fi
  brew install xcodegen
fi
xcodegen --version

echo "== 4. Copying the Rasti sources into place"
TMP=$(mktemp -d)
unzip -q rasti-m1.zip -d "$TMP"
SRC="$TMP/rasti"
cp -R "$SRC/Rasti" "$SRC/RastiTests" .
mkdir -p docs
cp -R "$SRC/docs/." docs/
cp "$SRC/.gitignore" "$SRC/README.md" .
find Rasti RastiTests -name '.gitkeep' -delete
echo "Swift files: $(find Rasti RastiTests -name '*.swift' | wc -l | tr -d ' ') (expected 38)"

echo "== 5. Writing project.yml"
cat > project.yml <<'YAML'
name: Rasti
options:
  bundleIdPrefix: com.rastawarlord
  deploymentTarget:
    iOS: "17.0"
  createIntermediateGroups: true
settings:
  base:
    SWIFT_VERSION: "6.0"
    SWIFT_DEFAULT_ACTOR_ISOLATION: nonisolated
    TARGETED_DEVICE_FAMILY: "1,2"
    CODE_SIGN_STYLE: Automatic
targets:
  Rasti:
    type: application
    platform: iOS
    sources:
      - path: Rasti
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.rastawarlord.rasti
        PRODUCT_NAME: Rasti
        MARKETING_VERSION: "0.1.0"
        CURRENT_PROJECT_VERSION: "1"
        SUPPORTS_MACCATALYST: NO
        SUPPORTS_XR_DESIGNED_FOR_IPAD: NO
    info:
      path: Config/Info.plist
      properties:
        CFBundleDisplayName: Rasti
        UILaunchScreen: {}
        UIBackgroundModes:
          - remote-notification
        UISupportedInterfaceOrientations:
          - UIInterfaceOrientationPortrait
          - UIInterfaceOrientationLandscapeLeft
          - UIInterfaceOrientationLandscapeRight
  RastiTests:
    type: bundle.unit-test
    platform: iOS
    sources:
      - path: RastiTests
    dependencies:
      - target: Rasti
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.rastawarlord.rastiTests
        TEST_HOST: "$(BUILT_PRODUCTS_DIR)/Rasti.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Rasti"
        BUNDLE_LOADER: "$(TEST_HOST)"
schemes:
  Rasti:
    build:
      targets:
        Rasti: all
        RastiTests: [test]
    test:
      targets:
        - RastiTests
YAML

echo "== 6. Generating Rasti.xcodeproj"
xcodegen generate --spec project.yml
test -d Rasti.xcodeproj
xcodebuild -list -project Rasti.xcodeproj

echo "== 7. Checking build settings"
xcodebuild -project Rasti.xcodeproj -scheme Rasti -showBuildSettings 2>/dev/null \
  | grep -E " (IPHONEOS_DEPLOYMENT_TARGET|SWIFT_VERSION|SWIFT_DEFAULT_ACTOR_ISOLATION|PRODUCT_BUNDLE_IDENTIFIER) =" || true

# Simulator names and IDs, from this Mac's installed simulators
IPHONE=$(xcrun simctl list devices available | grep "iPhone" | head -1 | sed -E 's/^ *(.*) \([0-9A-F-]{36}\).*$/\1/')
IPAD=$(xcrun simctl list devices available | grep "iPad" | head -1 | sed -E 's/^ *(.*) \([0-9A-F-]{36}\).*$/\1/')
IPHONE_ID=$(xcrun simctl list devices available | grep -m1 "$IPHONE (" | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
echo "iPhone simulator: $IPHONE"
echo "iPad simulator:   $IPAD"

echo "== 8. Building for iPhone and iPad"
xcodebuild -project Rasti.xcodeproj -scheme Rasti -destination "platform=iOS Simulator,name=$IPHONE" build \
  | tee build-logs/build-iphone.log | tail -3
xcodebuild -project Rasti.xcodeproj -scheme Rasti -destination "platform=iOS Simulator,name=$IPAD" build \
  | tee build-logs/build-ipad.log | tail -3
echo "Warnings: $(grep -c 'warning:' build-logs/build-iphone.log build-logs/build-ipad.log | tr '\n' ' ')"

echo "== 9. Running the tests"
xcodebuild -project Rasti.xcodeproj -scheme Rasti -destination "platform=iOS Simulator,name=$IPHONE" test \
  | tee build-logs/test.log | tail -5

echo "== 10. Launching the app in the iPhone simulator"
xcodebuild -project Rasti.xcodeproj -scheme Rasti -destination "platform=iOS Simulator,name=$IPHONE" \
  -derivedDataPath build-dd build > /dev/null
APP=$(find build-dd -name 'Rasti.app' -path '*iphonesimulator*' | head -1)
open -a Simulator
xcrun simctl boot "$IPHONE_ID" 2>/dev/null || true
xcrun simctl install "$IPHONE_ID" "$APP"
xcrun simctl launch "$IPHONE_ID" com.rastawarlord.rasti

echo ""
echo "Done. The project is at $PROJ/Rasti.xcodeproj"
echo "If any step failed, copy the last 20 lines above and send them to Claude."
