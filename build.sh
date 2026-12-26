#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
source ./signing.sh
check_identifier Info.plist
check_identity
installed=/Applications/Editer.app
if [[ -e "$installed" ]]; then
    verify_editer "$installed"
fi
mkdir -p build
stage=$(mktemp -d "$PWD/build/.sign.XXXXXXXX")
trap 'rm -rf -- "$stage"' EXIT
app="$stage/Editer.app"
mkdir -p "$app/Contents/MacOS"
EDITER_STAGE="$stage" node build.mjs
swift icon.swift
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/"
swiftc ${QA:+-DQA} -target arm64-apple-macos14.0 -O main.swift Document.swift -o "$app/Contents/MacOS/Editer"
/usr/bin/codesign --force --sign "$EDITER_CERT" -r="designated => $EDITER_DR" "$app"
verify_editer "$app"
out=build
if [[ -n "${QA:-}" ]]; then out=build/qa; fi
mkdir -p "$out"
if [[ -e "$out/Editer.app" ]]; then mv "$out/Editer.app" "$stage/previous.app"; fi
if ! mv "$app" "$out/Editer.app"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$out/Editer.app"; fi
    exit 1
fi
print "Verified $out/Editer.app ($EDITER_ID, YOHAL Local Code Signing)"
