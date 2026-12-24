#!/bin/bash
# 打包脚本的发布门测试：假仓库加假工具，不编译、不签名、不联网，几秒跑完。
# 守住三件事：任何一步失败，输出目录不多出包、旧的正式包也不动；SKIP_NOTARY 只认 1；试打包不占正式文件名。
set -euo pipefail
cd "$(dirname "$0")/.."
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
mkdir -p "$T/repo/scripts/dmg" "$T/repo/app" "$T/repo/mediaremote-adapter/bin" "$T/bin"
cp scripts/package-dmg.sh "$T/repo/scripts/"
echo 9.9.9 > "$T/repo/app/VERSION"
touch "$T/repo/LICENSE" "$T/repo/mediaremote-adapter/LICENSE" "$T/repo/mediaremote-adapter/bin/mediaremote-adapter.pl"
echo 'mkdir -p "$1"' > "$T/repo/scripts/build-adapter.sh"
cat > "$T/repo/app/build.sh" <<'S'
A="$(dirname "$0")/Reverie.app/Contents"; F="$A/Resources/mediaremote-adapter/build/MediaRemoteAdapter.framework"
mkdir -p "$A/MacOS" "$F"; touch "$A/MacOS/Reverie" "$F/MediaRemoteAdapter"
S
stub() { printf '#!/bin/bash\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
stub security 'echo "  1) ABC \"Developer ID Application: Test (T)\""'
stub codesign 'case "$*" in *.dmg) [ "$BREAK" != sign ];; esac'
stub lipo 'echo "x86_64 arm64"'
stub hdiutil '[ "$BREAK" != verify ]'
stub ditto 'touch "${@: -1}"'
stub uvx 'echo new > "${@: -1}"'
stub spctl '[ "$BREAK" != spctl ]'
stub plutil '[ "$2" = status ] && { [ "$BREAK" = notary ] && echo Invalid || echo Accepted; } || echo id'
stub xcrun 'case "$1 $2 $*" in "stapler staple"*.dmg) [ "$BREAK" != staple ];; esac'

fail=0
pack() { env PATH="$T/bin:$PATH" BREAK="$1" ${2:+"$2"} bash "$T/repo/scripts/package-dmg.sh" "$T/out" >"$T/log" 2>&1; }     # 第二个参数是额外的环境变量
check() { if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FAIL $1：要「$3」，得「$2」"; sed 's/^/     /' "$T/log"; fail=1; fi; }
listing() { (cd "$T/out" 2>/dev/null && find . -type f | sort | xargs); }

for step in sign notary staple spctl verify; do
  rm -rf "$T/out"; mkdir "$T/out"; echo old > "$T/out/Reverie-9.9.9.dmg"
  if pack "$step"; then check "$step 失败时脚本要报错" 成功 失败; fi
  check "$step 失败：不多出包，旧包还在" "$(listing) $(cat "$T/out/Reverie-9.9.9.dmg")" "./Reverie-9.9.9.dmg old"
done
rm -rf "$T/out"
for v in 0 yes; do
  if pack none "SKIP_NOTARY=$v"; then check "SKIP_NOTARY=$v 要拒绝" 成功 失败; fi
  check "SKIP_NOTARY=$v 不出包" "$(listing)" ""
done
pack none SKIP_NOTARY=1 || fail=1
check "试打包另放，名字带 unnotarized" "$(listing)" "./trial/Reverie-9.9.9-unnotarized.dmg"
pack none || fail=1
pack none & a=$!; pack none & b=$!; wait $a || fail=1; wait $b || fail=1     # 两个同时打，不互相截断、不留暂存文件
check "包的内容和权限" "$(cat "$T/out/Reverie-9.9.9.dmg") $(stat -f %Lp "$T/out/Reverie-9.9.9.dmg")" "new 644"
check "全过才有正式包" "$(listing)" "./Reverie-9.9.9.dmg ./trial/Reverie-9.9.9-unnotarized.dmg"
[ "$fail" = 0 ] && echo "打包发布门测试通过" || exit 1
