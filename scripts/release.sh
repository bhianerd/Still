#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${APPLE_TEAM_ID:?}" "${ASC_KEY_ID:?}" "${ASC_ISSUER_ID:?}"
build=${1:?Supply a numeric build number}
[[ "$build" =~ ^[1-9][0-9]*$ ]] || exit 2
version=$(awk '/MARKETING_VERSION:/{gsub(/[^0-9.]/,"",$2);print $2;exit}' project.yml)
tag="v$version-build$build"
if git rev-parse -q --verify "refs/tags/$tag" >/dev/null; then echo "Already uploaded $tag"; exit 0; fi
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
umask 077
if [[ -n "${ASC_KEY:-}" ]]; then
  ASC_KEY_PATH="$tmp/AuthKey_$ASC_KEY_ID.p8"
  printf '%s\n' "$ASC_KEY" >"$ASC_KEY_PATH"
  unset ASC_KEY
fi
auth=(-allowProvisioningUpdates -authenticationKeyPath "${ASC_KEY_PATH:?}" -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID")
scripts/test.sh
: "${META_CLIENT_TOKEN:?Set the Meta ClientToken in the testflight environment}"
[[ "$META_CLIENT_TOKEN" =~ ^[a-zA-Z0-9_-]+$ ]] || exit 2
printf 'CLIENT_TOKEN = %s\n' "$META_CLIENT_TOKEN" >"$tmp/meta.xcconfig"
unset META_CLIENT_TOKEN
xcodebuild -project Still.xcodeproj -scheme Still -configuration Release -destination 'generic/platform=iOS' \
  -xcconfig "$tmp/meta.xcconfig" -onlyUsePackageVersionsFromResolvedFile -archivePath "$tmp/Still.xcarchive" \
  DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CURRENT_PROJECT_VERSION="$build" CODE_SIGNING_ALLOWED=NO archive
info="$tmp/Still.xcarchive/Products/Applications/Still.app/Info.plist"
[[ -n "$(plutil -extract MWDAT.ClientToken raw "$info")" ]] || exit 2
for plist in "$info" "$tmp/Still.xcarchive/Products/Applications/Still.app/Watch/StillWatch.app/Info.plist"; do
  [[ "$(plutil -extract CFBundleShortVersionString raw "$plist")" == "$version" && "$(plutil -extract CFBundleVersion raw "$plist")" == "$build" ]] \
    || { echo "Archived version in $plist does not match $version ($build)" >&2; exit 2; }
done
cat >"$tmp/export.plist" <<PLIST
<plist version="1.0"><dict>
<key>method</key><string>app-store-connect</string>
<key>destination</key><string>upload</string>
<key>signingStyle</key><string>automatic</string>
<key>teamID</key><string>$APPLE_TEAM_ID</string>
<key>manageAppVersionAndBuildNumber</key><false/>
</dict></plist>
PLIST
xcodebuild -exportArchive -archivePath "$tmp/Still.xcarchive" -exportPath "$tmp/export" -exportOptionsPlist "$tmp/export.plist" "${auth[@]}"
git tag -a "$tag" -m "$(awk '/^## / {if (active) exit; active=1;next} active {print}' CHANGELOG.md)"
git push origin "refs/tags/$tag"
