#!/bin/sh
# workflow-guards.tests.sh — 「GA を作る経路は promote-release.yml の dispatch 1 本だけ」を workflow の文面で固定する。
# （板 #936 系統⑤③・n=1805）exit 0 が全緑。陽性対照（直した現物が通る）と陰性対照（危ない形に戻すと落ちる）を対で置く。
set -eu
here=$(cd "$(dirname "$0")" && pwd)
wf="$here/../../workflows"
pass=0; fail=0

# 判定: build-release.yml の `gh release create` は pre-release・Latest にしない。`--latest`（=true）を渡さない
check_build() {
    f=$1
    block=$(awk '/gh release create/{p=1} p{print} p&&!/\\$/{p=0}' "$f")
    [ -n "$block" ] || return 1
    printf '%s\n' "$block" | grep -q -- '--prerelease' || return 1
    printf '%s\n' "$block" | grep -q -- '--latest=false' || return 1
    ! printf '%s\n' "$block" | grep -Eq -- '--latest([[:space:]]|\\|$)' || return 1
    ! grep -Eq 'gh release edit[^#]*--latest' "$f" || return 1
    return 0
}
# 判定: promote-release.yml は workflow_dispatch だけで起動する
check_promote() {
    f=$1
    on=$(awk '/^on:/{p=1;next} p&&/^[a-z]/{p=0} p{print}' "$f")
    printf '%s\n' "$on" | grep -q 'workflow_dispatch:' || return 1
    ! printf '%s\n' "$on" | grep -Eq '^[[:space:]]+(schedule|push|pull_request|pull_request_target|workflow_run|release):' || return 1
    return 0
}
# 判定: 版で違う名前（Setup の exe・dmg の名）を workflow に直に書かない。正本は brand.sh の表だけ（n=6105）
#   コメント行（先頭が #）は数えない。installer/BlueLampSetup.iss（両版が共有する元）は名前でないので除く。
check_no_brand_literal() {
    f=$1
    ! grep -v '^[[:space:]]*#' "$f" | grep -v 'installer/BlueLampSetup.iss' | grep -Eq '(BlueLamp|BizBoost)Setup\.(exe|dmg)' || return 1
    return 0
}
# 判定: promote-release.yml は GA に昇格する（gh release edit）より前に windows-gate の判定器を呼ぶ（箱 n=6450）
check_windows_gate() {
    f=$1
    g=$(grep -n 'sh \.github/scripts/assert-windows-gate\.sh' "$f" | head -1 | cut -d: -f1)
    e=$(grep -n 'gh release edit' "$f" | head -1 | cut -d: -f1)
    [ -n "$g" ] && [ -n "$e" ] && [ "$g" -lt "$e" ] || return 1
    return 0
}
# 判定: promote-release.yml は判定器を呼ぶ前に判定器の単体テストを撃つ（v1 の行・dns の無い行が赤になることを
#   毎回の昇格で確かめる・箱 n=6460）
check_windows_gate_tests() {
    f=$1
    t=$(grep -n 'sh \.github/scripts/tests/assert-windows-gate\.tests\.sh' "$f" | head -1 | cut -d: -f1)
    g=$(grep -n 'sh \.github/scripts/assert-windows-gate\.sh' "$f" | head -1 | cut -d: -f1)
    [ -n "$t" ] && [ -n "$g" ] && [ "$t" -lt "$g" ] || return 1
    return 0
}
ok() { _l=$1; shift; if "$@"; then pass=$((pass+1)); else printf 'FAIL(合格するはずが落ちた): %s\n' "$_l" >&2; fail=$((fail+1)); fi; }
ng() { _l=$1; shift; if "$@"; then printf 'FAIL(落ちるはずが合格した): %s\n' "$_l" >&2; fail=$((fail+1)); else pass=$((pass+1)); fi; }

ok '陽性対照: build-release.yml は pre-release しか作らない' check_build "$wf/build-release.yml"
ok '陽性対照: promote-release.yml は dispatch だけ'          check_promote "$wf/promote-release.yml"
ok '陽性対照: promote は GA の前に windows-gate を確かめる'   check_windows_gate "$wf/promote-release.yml"
ok '陽性対照: promote は判定器の前にその単体テストを撃つ'   check_windows_gate_tests "$wf/promote-release.yml"

for w in build-release release-macos promote-release; do
    ok "陽性対照: $w.yml は版の名前を直に書かない" check_no_brand_literal "$wf/$w.yml"
done
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
sed 's/"\$BL_SETUP_DMG" SHA256SUMS.txt; do/BlueLampSetup.dmg SHA256SUMS.txt; do/' "$wf/release-macos.yml" > "$tmp/m1.yml"
ng '陰性対照: 版の名前を直に書くと落ちる'                    check_no_brand_literal "$tmp/m1.yml"
sed 's/--latest=false/--latest/' "$wf/build-release.yml" > "$tmp/b1.yml"
ng '陰性対照: --latest（自動 GA）に戻すと落ちる'            check_build "$tmp/b1.yml"
grep -v -- '--prerelease \\' "$wf/build-release.yml" > "$tmp/b2.yml"
ng '陰性対照: --prerelease を外すと落ちる'                  check_build "$tmp/b2.yml"
awk '{print} /^  workflow_dispatch:/{print "  schedule:"; print "    - cron: '"'"'0 0 * * *'"'"'"}' "$wf/promote-release.yml" > "$tmp/p1.yml"
ng '陰性対照: promote に schedule を足すと落ちる'           check_promote "$tmp/p1.yml"

grep -v 'sh \.github/scripts/assert-windows-gate\.sh' "$wf/promote-release.yml" > "$tmp/p2.yml"
ng '陰性対照: promote から windows-gate の判定を外すと落ちる' check_windows_gate "$tmp/p2.yml"
grep -v 'sh \.github/scripts/tests/assert-windows-gate\.tests\.sh' "$wf/promote-release.yml" > "$tmp/p3.yml"
ng '陰性対照: promote から判定器の単体テストを外すと落ちる' check_windows_gate_tests "$tmp/p3.yml"

printf 'workflow-guards: %s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
