#!/bin/bash
# 出对外安装包：Apple 芯片和 Intel 通用的 Reverie.app → Developer ID 签名 → 苹果公证 → 签好的 DMG。
# 用法：bash scripts/package-dmg.sh [输出目录，默认 dist]
#   REVERIE_NOTARY_PROFILE  notarytool 存在钥匙串里的凭据名，默认 notary
#   REVERIE_DIST_IDENTITY   签名证书，默认用钥匙串里唯一的 Developer ID Application
#   SKIP_NOTARY=1           只签名不送公证，用来试打包；只认 1，成品放在 <输出目录>/trial/ 且名字带 unnotarized，不会盖掉正式包
# 全程在临时目录里做，签名、公证、系统核验都过了才放进输出目录；中途失败，输出目录里不会多出包。
# 在临时副本里编译，不碰 app/Reverie.app，也不碰本机已装的那份。本机部署仍然走 scripts/deploy.sh。
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT="$PWD"
OUT="${1:-dist}"; mkdir -p "$OUT"; OUT="$(cd "$OUT" && pwd)"
VERSION="$(cat app/VERSION)"
PROFILE="${REVERIE_NOTARY_PROFILE:-notary}"
say() { printf '==> %s\n' "$*"; }
die() { echo "打包失败：$*" >&2; exit 1; }
case "${SKIP_NOTARY-}" in
  "") NOTARIZE=1; NAME="Reverie-$VERSION.dmg" ;;
  1) NOTARIZE=""; OUT="$OUT/trial"; mkdir -p "$OUT"; NAME="Reverie-$VERSION-unnotarized.dmg" ;;
  *) die "SKIP_NOTARY 只能是 1（试打包）或不设，现在是「${SKIP_NOTARY}」" ;;
esac

IDENT="${REVERIE_DIST_IDENTITY:-}"
if [ -z "$IDENT" ]; then
  FOUND="$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: .*\)"/\1/p' | sort -u)"
  [ "$(printf '%s\n' "$FOUND" | grep -c .)" = 1 ] || die "钥匙串里要正好有一张 Developer ID Application 证书；有多张时用 REVERIE_DIST_IDENTITY 指定"
  IDENT="$FOUND"
fi
command -v uvx >/dev/null || die "缺 uv（排版 DMG 窗口用）：brew install uv"
if [ -n "$NOTARIZE" ]; then
  xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1 || die "公证凭据「${PROFILE}」不可用"
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/reverie-dmg.XXXXXX")"
PART=""
trap 'rm -rf "$WORK"; [ -z "$PART" ] || rm -f "$PART"' EXIT
DMG="$WORK/$NAME"
APP="$WORK/app/Reverie.app"

say "编译 Reverie ${VERSION}（arm64 + x86_64）"
rsync -a --exclude .build --exclude Reverie.app app "$WORK/"
mkdir -p "$WORK/mediaremote-adapter/bin"
cp mediaremote-adapter/bin/mediaremote-adapter.pl "$WORK/mediaremote-adapter/bin/"
bash scripts/build-adapter.sh "$WORK/mediaremote-adapter/build"
cp mediaremote-adapter/LICENSE "$WORK/adapter-license"
# 这里先临时签名，下面统一换成 Developer ID。
REVERIE_ARCHS="arm64 x86_64" REVERIE_SIGN_IDENTITY="reverie-unsigned" REVERIE_ALLOW_ADHOC=1 bash "$WORK/app/build.sh" 2>/dev/null
mkdir -p "$APP/Contents/Resources/Licenses"
cp LICENSE "$APP/Contents/Resources/Licenses/Reverie.txt"
cp "$WORK/adapter-license" "$APP/Contents/Resources/Licenses/mediaremote-adapter.txt"

say "签名（从里到外，开启强化运行时）"
sign() { codesign --force --options runtime --timestamp --sign "$IDENT" "$@" 2>/dev/null || die "codesign：${*: -1}"; }
sign "$APP/Contents/Resources/mediaremote-adapter/build/MediaRemoteAdapter.framework"
sign --entitlements scripts/dmg/Reverie.entitlements "$APP"
codesign --verify --deep --strict "$APP" || die "签名校验不通过"
for bin in "$APP/Contents/MacOS/Reverie" "$APP/Contents/Resources/mediaremote-adapter/build/MediaRemoteAdapter.framework/MediaRemoteAdapter"; do
  [ "$(lipo -archs "$bin" | tr ' ' '\n' | sort | xargs)" = "arm64 x86_64" ] || die "${bin##*/} 不是双架构：$(lipo -archs "$bin")"
done

notarize() {
  xcrun notarytool submit "$1" --keychain-profile "$PROFILE" --wait --timeout 30m --output-format plist > "$WORK/notary.plist" || true
  [ "$(plutil -extract status raw "$WORK/notary.plist" 2>/dev/null)" = Accepted ] && return
  xcrun notarytool log "$(plutil -extract id raw "$WORK/notary.plist")" --keychain-profile "$PROFILE" >&2 || true
  die "苹果没有通过公证：$1"
}
if [ -n "$NOTARIZE" ]; then
  # App 自己也钉上公证票据：从 DMG 拖出来以后，断网第一次打开也能过。
  say "公证 App"
  ditto -c -k --keepParent "$APP" "$WORK/Reverie.zip"
  notarize "$WORK/Reverie.zip"
  xcrun stapler staple -q "$APP"
fi

say "做 DMG"
uvx --quiet --from 'dmgbuild==2.0.0' dmgbuild -s scripts/dmg/settings.py -D app="$APP" -D root="$ROOT" "Reverie" "$DMG" >/dev/null
sign "$DMG"
if [ -n "$NOTARIZE" ]; then
  say "公证 DMG"
  notarize "$DMG"
  xcrun stapler staple -q "$DMG"
  xcrun stapler validate -q "$DMG"
  spctl --assess --type open --context context:primary-signature "$DMG" || die "系统不认这个 DMG"
  spctl --assess --type execute "$APP" || die "系统不认这个 App"
fi
hdiutil verify -quiet "$DMG"
# 暂存文件每次运行各用各的，两个打包同时跑也不会互相截断；改名是一步完成的。
PART="$(mktemp "$OUT/.$NAME.XXXXXX")"
cp "$DMG" "$PART"
chmod 644 "$PART"
mv -f "$PART" "$OUT/$NAME"
say "完成：$OUT/${NAME}（$(du -h "$OUT/$NAME" | cut -f1 | tr -d ' ')）$([ -n "$NOTARIZE" ] && echo '已公证' || echo '没送公证，别发出去')"
shasum -a 256 "$OUT/$NAME"
