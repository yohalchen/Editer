#!/bin/zsh
set -eu
cd "${0:A:h}"
app=build/Editer.app
mkdir -p "$app/Contents/MacOS"
node build.mjs
swift icon.swift
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/"
swiftc ${QA:+-DQA} -target arm64-apple-macos14.0 -O main.swift Document.swift -o "$app/Contents/MacOS/Editer"
codesign --force --sign - "$app"
codesign --verify --strict --deep "$app"
