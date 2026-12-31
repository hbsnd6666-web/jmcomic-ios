#!/bin/bash
# 在 macOS + Xcode 环境下运行：编译生成未签名 IPA，随后用你自己的证书签名。
# 用法：./build.sh
set -euo pipefail
cd "$(dirname "$0")"

CONFIG="${CONFIG:-Release}"
OUT="build"
APP="$OUT/DerivedData/Build/Products/$CONFIG-iphoneos/JMComic.app"

rm -rf "$OUT"
mkdir -p "$OUT/Payload"

xcodebuild -project JMComic.xcodeproj -scheme JMComic -configuration "$CONFIG" \
  -sdk iphoneos -derivedDataPath "$OUT/DerivedData" \
  CODE_SIGNING_ALLOWED=NO build

cp -R "$APP" "$OUT/Payload/"
(cd "$OUT" && zip -qry JMComic-unsigned.ipa Payload)

echo ""
echo "已生成未签名安装包: $OUT/JMComic-unsigned.ipa"
echo ""
echo "签名方式一（推荐，Xcode 图形界面）："
echo "  用 Xcode 打开 JMComic.xcodeproj，选好你的 Team，Product -> Archive -> Distribute App"
echo ""
echo "签名方式二（命令行，对未签名 IPA 重签名）："
echo "  unzip -q build/JMComic-unsigned.ipa -d build/sign"
echo "  cp <你的.mobileprovision> build/sign/Payload/JMComic.app/embedded.mobileprovision"
echo "  codesign -f -s \"iPhone Distribution: <你的证书名>\" --entitlements <你的.entitlements> build/sign/Payload/JMComic.app"
echo "  (cd build/sign && zip -qry ../JMComic-signed.ipa Payload)"
