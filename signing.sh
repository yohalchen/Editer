#!/bin/zsh
# Public fingerprint of the signing certificate. No private key is distributed.
readonly EDITER_ID=cn.yohal.Editer
readonly EDITER_CERT=4B324E0A2F997B8E1406A4A37AEA8AE8FA973242
readonly EDITER_DR="identifier \"$EDITER_ID\" and certificate leaf = H\"$EDITER_CERT\""

check_identifier() {
    local actual
    actual=$(/usr/bin/plutil -extract CFBundleIdentifier raw "$1") || return 1
    [[ "$actual" == "$EDITER_ID" ]] || { print -u2 "Unexpected Bundle ID: $actual"; return 1; }
}

verify_editer() {
    local bundle=$1 dr
    check_identifier "$bundle/Contents/Info.plist" || return 1
    /usr/bin/codesign --verify --deep --strict -R="$EDITER_DR" "$bundle" || return 1
    dr=$(/usr/bin/codesign -dr - "$bundle" 2>&1) || return 1
    [[ "${dr:l}" == *"designated => ${EDITER_DR:l}" ]] || { print -u2 "Unexpected designated requirement: $dr"; return 1; }
}

check_identity() {
    local identities
    identities=$(/usr/bin/security find-identity -v -p codesigning) || return 1
    [[ "$identities" == *"$EDITER_CERT \"YOHAL Local Code Signing\""* ]] || {
        print -u2 "YOHAL Local Code Signing identity unavailable. Build stopped."
        return 1
    }
}
