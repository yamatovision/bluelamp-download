#!/bin/sh
# brand.sh — 版（brand）ごとの違いを持つ唯一の表（箱 n=6105）。
#   BlueLamp 版（yamatovision/bluelamp-download）も BizBoost 版（mikoto-co-jp/bizboost-download）も、
#   このリポの 3 本の workflow（workflow_call）で出す。版で違う値はここにだけ書く（⛔ workflow に写さない）。
#
# 使い方: sh brand.sh <brand> <出す先のリポ（$GITHUB_REPOSITORY）>
#   標準出力に KEY=VALUE を 1 行ずつ出す（$GITHUB_ENV へそのまま足す）。exit 0 が合格。
#   🔒 版と出す先のリポの組を固定する＝BizBoost の物を BlueLamp の配布先へ（また逆へ）出す呼び方は落とす。
set -u
brand=${1-}
repo=${2-}
case "$brand" in
    bluelamp)
        want_repo='yamatovision/bluelamp-download'
        setup='BlueLampSetup'
        sign_name='ブルーランプ'
        ;;
    bizboost)
        want_repo='mikoto-co-jp/bizboost-download'
        setup='BizBoostSetup'
        sign_name='BizBoost'
        ;;
    *)
        echo "知らない brand: '${brand}'（bluelamp|bizboost）"
        exit 1
        ;;
esac
if [ "$repo" != "$want_repo" ]; then
    echo "brand ${brand} は ${want_repo} へだけ出す（呼んだリポ: '${repo}'）"
    exit 1
fi
printf 'BL_BRAND=%s\n' "$brand"
printf 'BL_SETUP_NAME=%s\n' "$setup"
printf 'BL_SETUP_EXE=%s.exe\n' "$setup"
printf 'BL_SETUP_DMG=%s.dmg\n' "$setup"
printf 'BL_SIGN_NAME=%s\n' "$sign_name"
printf 'BL_DOWNLOAD_URL=https://github.com/%s\n' "$want_repo"
exit 0
