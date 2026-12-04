#!/bin/sh
# brand.tests.sh — brand.sh の表と「版と出す先の組」の固定。exit 0 が全緑。陽性と陰性を対で置く。
set -u
here=$(cd "$(dirname "$0")" && pwd)
b="$here/../brand.sh"
pass=0; fail=0
ok() { _l=$1; shift; if "$@" >/dev/null; then pass=$((pass+1)); else printf 'FAIL(合格するはずが落ちた): %s\n' "$_l" >&2; fail=$((fail+1)); fi; }
ng() { _l=$1; shift; if "$@" >/dev/null; then printf 'FAIL(落ちるはずが合格した): %s\n' "$_l" >&2; fail=$((fail+1)); else pass=$((pass+1)); fi; }
has() { sh "$b" "$1" "$2" | grep -qx "$3"; }

ok 'bluelamp は bluelamp-download へ出せる'        sh "$b" bluelamp yamatovision/bluelamp-download
ok 'bizboost は bizboost-download へ出せる'        sh "$b" bizboost mikoto-co-jp/bizboost-download
ng 'bizboost を bluelamp-download へ出すと落ちる'  sh "$b" bizboost yamatovision/bluelamp-download
ng 'bluelamp を bizboost-download へ出すと落ちる'  sh "$b" bluelamp mikoto-co-jp/bizboost-download
ng '知らない brand は落ちる'                       sh "$b" other yamatovision/bluelamp-download
ng 'brand が空なら落ちる'                          sh "$b" '' yamatovision/bluelamp-download
ok 'bluelamp の exe 名'  has bluelamp yamatovision/bluelamp-download 'BL_SETUP_EXE=BlueLampSetup.exe'
ok 'bluelamp の dmg 名'  has bluelamp yamatovision/bluelamp-download 'BL_SETUP_DMG=BlueLampSetup.dmg'
ok 'bluelamp の署名名'   has bluelamp yamatovision/bluelamp-download 'BL_SIGN_NAME=ブルーランプ'
ok 'bizboost の exe 名'  has bizboost mikoto-co-jp/bizboost-download 'BL_SETUP_EXE=BizBoostSetup.exe'
ok 'bizboost の dmg 名'  has bizboost mikoto-co-jp/bizboost-download 'BL_SETUP_DMG=BizBoostSetup.dmg'
ok 'bizboost の URL'     has bizboost mikoto-co-jp/bizboost-download 'BL_DOWNLOAD_URL=https://github.com/mikoto-co-jp/bizboost-download'

printf 'brand: %s passed, %s failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
