#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
swift test
settings=(CODE_SIGN_IDENTITY=- CODE_SIGNING_ALLOWED=YES ONLY_ACTIVE_ARCH=NO)
if [[ -n "${PF_VERSION:-}" ]]; then
  settings+=("MARKETING_VERSION=$PF_VERSION" "CURRENT_PROJECT_VERSION=${GITHUB_RUN_NUMBER:-1}")
fi
xcodebuild -project ProfileFlow.xcodeproj -scheme ProfileFlow -configuration Release \
  -derivedDataPath "$PWD/.derived" -destination 'generic/platform=macOS' \
  "${settings[@]}" build
app="$PWD/.derived/Build/Products/Release/ProfileFlow.app"
plutil -lint "$app/Contents/Info.plist"
codesign --verify --deep --strict --verbose=2 "$app"
lipo "$app/Contents/MacOS/ProfileFlow" -verify_arch x86_64 arm64
test -s "$app/Contents/Resources/public_suffix_list.dat"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
[[ -z "${PF_VERSION:-}" || "$version" == "$PF_VERSION" ]]
archive="$PWD/ProfileFlow-macOS.zip"
mkdir -p .derived/local
package_app() {
  ditto -c -k --keepParent "$app" ".derived/archive-$$.zip"
  mv ".derived/archive-$$.zip" "$archive"
}
if [[ -n "${DEVELOPER_ID:-}" || -n "${NOTARY_PROFILE:-}" ]]; then
  : "${DEVELOPER_ID:?Missing Developer ID Application identity}"
  : "${NOTARY_PROFILE:?Missing notarytool keychain profile}"
  codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$app"
  ditto -c -k --keepParent "$app" ".derived/notary-$$.zip"
  xcrun notarytool submit ".derived/notary-$$.zip" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$app"
  xcrun stapler validate "$app"
  codesign --verify --deep --strict "$app"
  spctl --assess --type execute "$app"
fi
package_app
shasum -a 256 ProfileFlow-macOS.zip > ProfileFlow-macOS.zip.sha256
if command -v node >/dev/null; then
  node Homebrew/cask.cjs "$version" > .derived/local/profileflow.rb
  if [[ -n "${GITHUB_REPOSITORY:-}" ]]; then
    mkdir -p .derived/Casks
    node Homebrew/cask.cjs "$version" "$GITHUB_REPOSITORY" > .derived/Casks/profileflow.rb
  fi
fi
echo "$app"
if [[ "${1:-}" == "--run" ]]; then open "$app"; fi
