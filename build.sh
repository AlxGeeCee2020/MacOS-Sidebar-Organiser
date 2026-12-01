#!/bin/zsh
set -eu
cd "${0:A:h}"
if [[ $(uname -s) != Darwin ]]; then print -u2 'Build requires macOS.'; exit 1; fi
SDK="${SDKROOT:-}"
if [[ -z "$SDK" ]]; then
  for candidate in /Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk /Library/Developer/CommandLineTools/SDKs/MacOSX26.sdk /Library/Developer/CommandLineTools/SDKs/MacOSX15.4.sdk; do
    if [[ -d "$candidate" ]]; then SDK="$candidate"; break; fi
  done
fi
if [[ -z "$SDK" ]]; then SDK=$(xcrun --sdk macosx --show-sdk-path); fi
print "Using SDK: $SDK"
APP="../output/Sidebar Organiser 0.6.3.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
xcrun --sdk macosx clang -isysroot "$SDK" \
  -mmacosx-version-min=14.0 -fobjc-arc -Wall -Wextra -Wno-unused-parameter \
  -Wno-deprecated-declarations -framework Cocoa -framework CoreServices -framework QuartzCore \
  FinderManager.m Groups.m ShortcutIcons.m -o "$APP/Contents/MacOS/SidebarManager"
cp Info.plist "$APP/Contents/Info.plist"
cp sidebar-manager-icon.png "$APP/Contents/Resources/sidebar-manager-icon.png"
xattr -rc "$APP" 2>/dev/null || true
codesign --force --sign - "$APP"
print "Built: ${PWD}/$APP"
open -R "$APP"
