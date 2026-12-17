#!/bin/sh
# assert-windows-gate.tests.sh — .github/scripts/assert-windows-gate.sh の単体テスト（箱 n=6450・v2 は n=6460・v3 は n=6782）。
#
# bats にも他のフレームワークにも依存しない（assert-release-assets.tests.sh と同じ流儀）。exit 0 が全緑。
# 🚨 判定器は **subprocess として起動する**（workflow が呼ぶのと同じ経路）。
# 🚨 陰性対照（落ちるべきものが落ちる）を必ず対で置く。
#
# 使い方: sh .github/scripts/tests/assert-windows-gate.tests.sh
set -eu

here=$(cd "$(dirname "$0")" && pwd)
target="$here/../assert-windows-gate.sh"
[ -f "$target" ] || { echo "判定器が無い: $target" >&2; exit 1; }

pass=0
fail=0

ok() {
    _label=$1
    shift
    if sh "$target" "$@" >/dev/null 2>&1; then
        pass=$((pass + 1))
    else
        printf 'FAIL(合格するはずが落ちた): %s\n  理由: %s\n' "$_label" "$(sh "$target" "$@" 2>&1 || true)" >&2
        fail=$((fail + 1))
    fi
}

ng() {
    _label=$1
    shift
    if sh "$target" "$@" >/dev/null 2>&1; then
        printf 'FAIL(落ちるはずが通った): %s\n' "$_label" >&2
        fail=$((fail + 1))
    else
        pass=$((pass + 1))
    fi
}

H_EXE='0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef'
H_EXE_UP='0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF0123456789ABCDEF'
H_DMG='2222222222222222222222222222222222222222222222222222222222222222'
H_OTHER='fedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210'

sums="$H_EXE  BlueLampSetup.exe
$H_DMG  BlueLampSetup.dmg"

TAIL='installer=7e299e6 cli=6.6.13 at=2026-12-10T03:04:05Z'
good="windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL"
body_good="## build-7e299e6
installer の commit: 7e299e6

$good"

# --- 陽性対照 ---------------------------------------------------------------
ok '4 条件を満たす行は通る'                     "$body_good" "$sums"
ok '行だけの本文でも通る'                       "$good" "$sums"
ok 'shapes の順が違っても通る' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ai:pass,dns:pass,firstedge:pass,ots:pass,admin:pass $TAIL" "$sums"
ok '鍵の順が違っても通る' \
   "windows-gate: v3 $TAIL shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass sha256=$H_EXE exe=BlueLampSetup.exe" "$sums"
# sha の大小文字: 16 進の値は同じ（PowerShell の Get-FileHash は大文字・shasum は小文字）
ok 'sha256 が大文字で SUMS が小文字でも通る' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_EXE_UP shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ok 'SUMS が大文字で行が小文字でも通る'          "$good" "$H_EXE_UP  BlueLampSetup.exe
$H_DMG  BlueLampSetup.dmg"
ok 'CRLF の本文と SUMS でも通る' \
   "$(printf '## build\r\n%s\r\n' "$good")" "$(printf '%s  BlueLampSetup.exe\r\n%s  BlueLampSetup.dmg\r\n' "$H_EXE" "$H_DMG")"
ok '行頭の字下げは許す'                         "  $good" "$sums"
ok 'at= の小数秒と +00:00 も通る' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass installer=7e299e6 cli=6.6.13 at=2026-12-10T03:04:05.123+00:00" "$sums"
ok 'installer= が 40 桁でも通る' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass installer=7e299e6aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa cli=6.6.13 at=2026-12-10T03:04:05Z" "$sums"
# 版の表（brand.sh の BL_SETUP_EXE）から名前を取る
if BL_SETUP_EXE=BizBoostSetup.exe sh "$target" \
     "windows-gate: v3 exe=BizBoostSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" \
     "$H_EXE  BizBoostSetup.exe
$H_DMG  BizBoostSetup.dmg" >/dev/null 2>&1; then pass=$((pass + 1)); else
    printf 'FAIL(合格するはずが落ちた): BizBoost 版の行は BL_SETUP_EXE=BizBoostSetup.exe で通る\n' >&2; fail=$((fail + 1)); fi

# --- ① 行の有無・本数・形 ---------------------------------------------------
ng '本文が空なら落ちる'                         '' "$sums"
ng 'SUMS が空なら落ちる'                        "$body_good" ''
ng '行が無い本文（今の pre-release の形）は落ちる' '## build-7e299e6
installer の commit: 7e299e6' "$sums"
ng '行が 2 本なら落ちる（同じ中身でも）'        "$good
$good" "$sums"
ng '行が 2 本なら落ちる（古い合格と新しい合格）' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_OTHER shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL
$good" "$sums"
ng '行の途中の windows-gate:（引用）は数えない' "説明: \`$good\`" "$sums"
# n=6460: v1（dns の無い 3 形・本番で使った形そのまま）は落ちる＝古い合格で GA にさせない
ng 'v1 の行（3 形・本番の形）は落ちる' \
   "windows-gate: v1 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass $TAIL" "$sums"
ng 'v1 の版で 4 形を書いても落ちる' \
   "windows-gate: v1 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
# n=6782: v2（ai＝会員の既定の道の無い 4 形）は落ちる＝会員がダブルクリックで撃つ道を測っていない合格で GA にさせない
ng 'v2 の行（ai の無い 4 形・本番の形）は落ちる' \
   "windows-gate: v2 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass $TAIL" "$sums"
ng 'v2 の版で 5 形を書いても落ちる' \
   "windows-gate: v2 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ng 'v3 で ai の無い 4 形は落ちる' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass $TAIL" "$sums"
ng 'v4 なら落ちる' \
   "windows-gate: v4 exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums" "$sums"
ng '版の語が無ければ落ちる' \
   "windows-gate: exe=BlueLampSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ng 'v3 に無い鍵は落ちる' \
   "$good extra=1" "$sums"
ng '同じ鍵の 2 度書きは落ちる' \
   "$good sha256=$H_EXE" "$sums"
ng 'key=value でない語は落ちる'                 "$good ok" "$sums"
ng '* が混じっても展開せずに落ちる'             "$good *" "$sums"
for k in installer cli at; do
    ng "${k}= が無ければ落ちる" \
       "$(printf '%s' "$good" | sed "s/ ${k}=[^ ]*//")" "$sums"
    ng "${k}= が空なら落ちる" \
       "$(printf '%s' "$good" | sed "s/ ${k}=[^ ]*/ ${k}=/")" "$sums"
done
ng 'installer= が 16 進でなければ落ちる'        "$(printf '%s' "$good" | sed 's/installer=7e299e6/installer=main123/')" "$sums"
ng 'installer= が 7 桁未満なら落ちる'           "$(printf '%s' "$good" | sed 's/installer=7e299e6/installer=7e299e/')" "$sums"
ng 'at= が UTC でなければ落ちる'                "$(printf '%s' "$good" | sed 's/at=2026-12-10T03:04:05Z/at=2026-12-10T12:04:05+09:00/')" "$sums"
ng 'at= が日付だけなら落ちる'                   "$(printf '%s' "$good" | sed 's/at=2026-12-10T03:04:05Z/at=2026-12-10Z/')" "$sums"

# --- ② exe の名 -------------------------------------------------------------
ng 'exe= が別の版の名なら落ちる' \
   "windows-gate: v3 exe=BizBoostSetup.exe sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ng 'exe= が部分一致（.zip 付き）なら落ちる' \
   "windows-gate: v3 exe=BlueLampSetup.exe.zip sha256=$H_EXE shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
if BL_SETUP_EXE=BizBoostSetup.exe sh "$target" "$good" "$H_EXE  BizBoostSetup.exe
$H_DMG  BizBoostSetup.dmg" >/dev/null 2>&1; then
    printf 'FAIL(落ちるはずが通った): BizBoost 版で BlueLamp の合格を持ち込むと落ちる\n' >&2; fail=$((fail + 1))
else pass=$((pass + 1)); fi

# --- ③ sha256 と SUMS -------------------------------------------------------
ng 'sha256 が SUMS の exe と違えば落ちる（別の exe で撃った合格）' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_OTHER shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ng 'sha256 が dmg の hash なら落ちる' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=$H_DMG shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ng 'sha256 が 63 桁なら落ちる' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=${H_EXE%?} shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ng 'sha256 が 16 進でなければ落ちる' \
   "windows-gate: v3 exe=BlueLampSetup.exe sha256=${H_EXE%?}g shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass $TAIL" "$sums"
ng 'SUMS に exe の行が無ければ落ちる'           "$good" "$H_DMG  BlueLampSetup.dmg"
ng 'SUMS に exe の行が 2 本なら落ちる'          "$good" "$sums
$H_EXE  BlueLampSetup.exe"

# --- ④ shapes ---------------------------------------------------------------
sh_line() { printf 'windows-gate: v3 exe=BlueLampSetup.exe sha256=%s shapes=%s %s' "$H_EXE" "$1" "$TAIL"; }
ng 'ots が fail なら落ちる'                     "$(sh_line ots:fail,admin:pass,firstedge:pass,dns:pass,ai:pass)" "$sums"
ng 'admin が skip なら落ちる'                   "$(sh_line ots:pass,admin:skip,firstedge:pass,dns:pass,ai:pass)" "$sums"
ng 'firstedge が PASS（大文字）なら落ちる'      "$(sh_line ots:pass,admin:pass,firstedge:PASS,dns:pass,ai:pass)" "$sums"
ng 'firstedge の結果が空なら落ちる'             "$(sh_line ots:pass,admin:pass,firstedge:,dns:pass,ai:pass)" "$sums"
ng 'firstedge が無ければ落ちる'                 "$(sh_line ots:pass,admin:pass,dns:pass,ai:pass)" "$sums"
ng 'ots が無ければ落ちる（self で代わりにしない）' "$(sh_line self:pass,admin:pass,firstedge:pass,dns:pass,ai:pass)" "$sums"
ng 'dns が fail なら落ちる（直す前の版＝券では起動できませんでした）' "$(sh_line ots:pass,admin:pass,firstedge:pass,dns:fail,ai:pass)" "$sums"
ng 'dns が無ければ落ちる（ai は在る）'          "$(sh_line ots:pass,admin:pass,firstedge:pass,ai:pass)" "$sums"
ng 'dns の結果が空なら落ちる'                   "$(sh_line ots:pass,admin:pass,firstedge:pass,dns:,ai:pass)" "$sums"
ng '6 つ目の形が混じれば落ちる'                 "$(sh_line ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass,reboot:pass)" "$sums"
ng '同じ形の 2 度書きは落ちる'                  "$(sh_line ots:pass,ots:pass,firstedge:pass,dns:pass,ai:pass)" "$sums"
ng 'dns の 2 度書きは落ちる'                    "$(sh_line ots:pass,admin:pass,dns:pass,dns:pass,ai:pass)" "$sums"
ng '<形>:<結果> でない項は落ちる'               "$(sh_line ots:pass,admin,firstedge:pass,dns:pass,ai:pass)" "$sums"
ng '空の項は落ちる'                             "$(sh_line ots:pass,,admin:pass,firstedge:pass,dns:pass,ai:pass)" "$sums"
ng 'ai が無ければ落ちる（4 形だけ＝v2 の形）'  "$(sh_line ots:pass,admin:pass,firstedge:pass,dns:pass)" "$sums"
ng 'ai が fail なら落ちる（会員の既定の道で AI が答えなかった）' "$(sh_line ots:pass,admin:pass,firstedge:pass,dns:pass,ai:fail)" "$sums"
ng 'ai の結果が空なら落ちる'                    "$(sh_line ots:pass,admin:pass,firstedge:pass,dns:pass,ai:)" "$sums"
ng 'ai の 2 度書きは落ちる'                     "$(sh_line ots:pass,admin:pass,firstedge:pass,ai:pass,ai:pass)" "$sums"
ok 'ai が先頭でも通る'                          "$(sh_line ai:pass,ots:pass,admin:pass,firstedge:pass,dns:pass)" "$sums"

printf 'assert-windows-gate: %s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
