#!/bin/sh
# 打正式包；带 --upload 才上传到 App Store Connect：scripts/testflight.sh [--upload]
# 每次上传前把 project.yml 里的 CURRENT_PROJECT_VERSION 加 1，再跑 xcodegen generate。
# 签名和上传都用 ~/.appstoreconnect/notary.env 里的 API 密钥，Xcode 不用登录账号。
set -eu
root=$(cd "$(dirname "$0")/.." && pwd)
out=$root/.build/release
. "$HOME/.appstoreconnect/notary.env"
auth="-allowProvisioningUpdates -authenticationKeyPath $NOTARY_KEY -authenticationKeyID $NOTARY_KEY_ID -authenticationKeyIssuerID $NOTARY_ISSUER"
rm -rf "$out"
mkdir -p "$out"
# shellcheck disable=SC2086
xcodebuild archive -quiet -project "$root/Zenyang.xcodeproj" -scheme Zenyang -configuration Release \
	-destination 'generic/platform=iOS' -derivedDataPath "$root/.build/dd-device" -archivePath "$out/Zenyang.xcarchive" $auth
# shellcheck disable=SC2086
xcodebuild -exportArchive -quiet -archivePath "$out/Zenyang.xcarchive" -exportPath "$out/export" \
	-exportOptionsPlist "$root/scripts/ExportOptions.plist" $auth
echo "打好了：$out/export/Zenyang.ipa"
[ "${1:-}" = "--upload" ] || exit 0
mkdir -p "$out/keys"
ln -s "$NOTARY_KEY" "$out/keys/AuthKey_$NOTARY_KEY_ID.p8"
API_PRIVATE_KEYS_DIR=$out/keys xcrun altool --upload-app -f "$out/export/Zenyang.ipa" -t ios \
	--apiKey "$NOTARY_KEY_ID" --apiIssuer "$NOTARY_ISSUER"
