#!/bin/bash
# App Store 스크린샷을 언어별로 촬영하고 fastlane/screenshots/<locale>/ 로 꺼낸다.
#
# ScreenshotTests 는 XCTAttachment 로 이미지를 .xcresult 안에 넣는다.
# 예전 주석이 가리키던 Scripts/extract_screenshots.sh 는 저장소에 없었다.
#
# 사용: Scripts/make_screenshots.sh [ko en ja]
#
# 주의: 레이아웃·스크린샷 테스트는 erase 한 시뮬레이터에서 돌린다.
#       시뮬레이터에 쌓인 데이터가 홈 콘텐츠 높이를 바꿔 하단 버튼을 밀어낸다.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DD="${DERIVED_DATA:-/tmp/everydomath-shots-dd}"
# App Store 슬롯에 맞는 해상도가 나오는 기기여야 한다.
#   6.9" 슬롯 = 1320x2868  → Pro Max 계열. "iPhone 18 Pro" 는 1206x2622(6.3")라 안 맞는다
#   13"  슬롯 = 2064x2752  → iPad Pro 13-inch
IPHONE="${IPHONE_DEVICE:-iPhone 18 Pro Max}"
IPAD="${IPAD_DEVICE:-iPad Pro 13-inch (M5)}"
LOCALES=("$@")
[ ${#LOCALES[@]} -eq 0 ] && LOCALES=(ko en ja)

# fastlane 로케일 이름은 en-US 다. 앱의 -AppleLanguages 는 en 을 쓴다.
fastlane_dir() { case "$1" in en) echo "en-US";; *) echo "$1";; esac; }
region()       { case "$1" in ko) echo "KR";; en) echo "US";; ja) echo "JP";; *) echo "US";; esac; }

udid_for() {
  xcrun simctl list devices available -j | python3 -c "
import sys,json
name=sys.argv[1]
for rt,ds in json.load(sys.stdin)['devices'].items():
    for d in ds:
        if d['name']==name: print(d['udid']); raise SystemExit
raise SystemExit('기기를 찾을 수 없다: '+name)
" "$1"
}

shoot() {                     # shoot <device-name> <lang> <prefix>
  local dev="$1" lang="$2" prefix="$3"
  local udid result out
  udid="$(udid_for "$dev")"
  result="$DD/res-$lang-$prefix.xcresult"
  out="$ROOT/fastlane/screenshots/$(fastlane_dir "$lang")"

  echo "── $dev / $lang ──"
  xcrun simctl shutdown "$udid" 2>/dev/null || true
  xcrun simctl erase "$udid"
  # 앱 언어(-AppleLanguages)만으로는 상태 막대가 바뀌지 않는다. iPad 는
  # 상태 막대에 날짜와 앱 이름을 띄우므로, 영어 스크린샷에
  # 「12월 29일 화요일 매일매일 수학」 이 찍혔다. 기기 언어를 맞춘다.
  xcrun simctl boot "$udid"
  xcrun simctl spawn "$udid" defaults write -g AppleLanguages -array "$lang"
  xcrun simctl spawn "$udid" defaults write -g AppleLocale "${lang}_$(region "$lang")"
  xcrun simctl shutdown "$udid"
  rm -rf "$result"

  xcodebuild test \
    -scheme EveryDoMath \
    -destination "platform=iOS Simulator,id=$udid" \
    -only-testing:EveryDoMathUITests/ScreenshotTests \
    -testLanguage "$lang" -testRegion "$(region "$lang")" \
    -derivedDataPath "$DD" \
    -resultBundlePath "$result" \
    > "$DD/log-$lang-$prefix.txt" 2>&1 \
    || { echo "  촬영 실패 — 로그: $DD/log-$lang-$prefix.txt"; tail -5 "$DD/log-$lang-$prefix.txt"; return 1; }

  mkdir -p "$out"
  local tmp="$DD/att-$lang-$prefix"
  rm -rf "$tmp"; mkdir -p "$tmp"
  xcrun xcresulttool export attachments --path "$result" --output-path "$tmp" >/dev/null

  # 언어는 -testLanguage 가 런너의 Locale 에 반영되고, UITestLabels 가
  # 거기서 읽는다. 환경변수로 넘기는 방법은 런너에 도달하지 않았다.

  # manifest.json 이 첨부 파일명과 원래 이름을 이어 준다.
  python3 - "$tmp" "$out" "$prefix" <<'PY'
import json, pathlib, re, shutil, sys
tmp, out, prefix = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
man = tmp / "manifest.json"
if not man.exists():
    sys.exit(f"manifest.json 이 없다: {tmp}")

# exportedFileName 은 "02_홈_0_<UUID>.png" 꼴이다. suggestedHumanReadableName 은
# 비어 있을 때가 있으므로, 파일명에서 꼬리표를 떼어 원래 이름을 복원한다.
TAIL = re.compile(r"_\d+_[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$")

n = 0
for test in json.loads(man.read_text()):
    for a in test.get("attachments", []):
        src = tmp / a.get("exportedFileName", "")
        if not src.exists():
            continue
        stem = pathlib.Path(a.get("suggestedHumanReadableName") or src.name).stem
        stem = TAIL.sub("", stem)
        if prefix and not stem.startswith(prefix):
            stem = prefix + stem
        # 진단 첨부(Spindump 등)가 .png 이름으로 섞여 나온다. 실제 PNG 만 꺼낸다.
        if src.read_bytes()[:8] != b"\x89PNG\r\n\x1a\n":
            continue
        shutil.copyfile(src, out / f"{stem}.png"); n += 1
print(f"  {n}장 → {out}")
PY
}

mkdir -p "$DD"
# 한 기기만 다시 찍을 때: DEVICES=ipad Scripts/make_screenshots.sh ja
DEVICES="${DEVICES:-iphone ipad}"
for lang in "${LOCALES[@]}"; do
  [[ " $DEVICES " == *" iphone "* ]] && shoot "$IPHONE" "$lang" ""
  [[ " $DEVICES " == *" ipad "* ]]   && shoot "$IPAD"   "$lang" "iPad_"
done
echo
echo "=== 결과 ==="
for lang in "${LOCALES[@]}"; do
  d="$ROOT/fastlane/screenshots/$(fastlane_dir "$lang")"
  echo "  $(fastlane_dir "$lang"): $(ls "$d" 2>/dev/null | wc -l | tr -d ' ')장"
done
