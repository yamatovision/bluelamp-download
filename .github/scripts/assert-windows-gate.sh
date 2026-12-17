#!/bin/sh
# assert-windows-gate.sh — pre-release（build-<sha7>）の本文に、会社の Windows の形の試験の合格の 1 行が
# 在り、その行が「いま昇格させる exe」の物であることを判定する。箱 n=6450・v2 は箱 n=6460・v3 は箱 n=6782。
#
# 使い方:
#   sh .github/scripts/assert-windows-gate.sh "<release の本文>" "<SHA256SUMS.txt の中身>"
#   合格 → exit 0 ／ 不合格・読めない → exit 1（理由を 1 行 stdout へ）
#
# 合格の 1 行（installer 側の試験が書く・2 席の約束・この形だけ）:
#   windows-gate: v3 exe=<BL_SETUP_EXE> sha256=<64 桁> shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass installer=<commit7> cli=<起動子の版> at=<UTC の ISO8601>
#   試験の正本は yamatovision/bluelamp-installer の build/win/gate/gate.sh（5 形）と build/win/walkthrough.ps1
#   （-Account ots|admin・-FirstEdge・-Net wsldns・-Road ai）。ai＝会員がダブルクリックで撃つ既定の道（AI の頁・
#   版の Windows の CLI・券で AI が答える。n=6720 から既定）。他の 4 形は /ROAD=classic を撃つ（n=6782）。dns＝会社の網（Windows は名前を引けて WSL の中だけ引けない）で、
#   直して AI が答えるか、直しを試した後に DNS の 1 行で止まる（n=6460）。
#   ⛔ v1（dns の無い 3 形の行）・v2（ai の無い 4 形の行）は受けない＝会員の既定の道を撃っていない古い合格で GA にさせない
#   （v2 のまま BizBoost の Windows の CLI が置き場に無い版が GA になり、会員が止まった＝n=6771）。
#
# 合格は次の 4 つを全部満たすときだけ（fail-safe defaults＝1 つでも測れなければ落とす）:
#   ① 行が本文にちょうど 1 本在る（0 本＝試験を撃っていない／2 本以上＝どれが今の版か決められない）・v3 の形
#   ② exe= が版の表（brand.sh の BL_SETUP_EXE）の名前と完全一致
#   ③ sha256= が SHA256SUMS.txt の exe の行と同じ（16 進の大小文字は同じ値として扱う＝PowerShell の
#      Get-FileHash は大文字・shasum は小文字）。違えば「別の exe で撃った合格」なので落とす
#   ④ shapes= が ots・admin・firstedge・dns・ai の 5 つちょうどで、5 つとも `pass`（小文字の pass だけ。PASS・fail・skip は落とす）
#   加えて installer=（7 桁以上の 16 進）・cli=（空でない）・at=（UTC の ISO8601・Z か +00:00）が在ること。
#   v3 に無い鍵・同じ鍵の 2 度書きは落とす（形を広げるときは版を上げる）。
#
# I-O を書かない（コマンドを走らせず・ファイルを読まず）。見る環境変数は BL_SETUP_EXE だけ
# （assert-release-assets.sh と同じ作法）。測る側は .github/workflows/promote-release.yml。
# 単体テストは tests/assert-windows-gate.tests.sh（この script を subprocess として起動する）。
# shellcheck shell=sh
set -u
set -f   # 行の語に * が混じってもファイル名に展開させない

WANT_EXE=${BL_SETUP_EXE:-BlueLampSetup.exe}
CR=$(printf '\r')

body=${1-}
sums=${2-}

if [ -z "$body" ]; then
    echo 'release の本文が空（windows-gate の行が無い＝会社の Windows の形の試験の合格なしでは GA にしない）'
    exit 1
fi
if [ -z "$sums" ]; then
    echo 'SHA256SUMS.txt の中身が空（測れていないものを合格にしない）'
    exit 1
fi

# 16 進の英字を小文字にする（外のコマンドを使わない）
lower_hex() {
    _s=$1
    _o=''
    while [ -n "$_s" ]; do
        _c=${_s%"${_s#?}"}
        _s=${_s#?}
        case "$_c" in
            A) _c=a ;; B) _c=b ;; C) _c=c ;; D) _c=d ;; E) _c=e ;; F) _c=f ;;
        esac
        _o=$_o$_c
    done
    printf '%s' "$_o"
}

is_hex64() {
    [ "${#1}" -eq 64 ] || return 1
    case "$1" in *[!0-9a-fA-F]*) return 1 ;; esac
    return 0
}

# --- ① 本文に windows-gate の行がちょうど 1 本 -----------------------------
gate=''
n_gate=0
oldifs=$IFS
IFS='
'
for line in $body; do
    line=${line%"$CR"}
    # 行頭の空白は許す（本文の字下げ）。⛔ 行の途中の windows-gate:（引用・説明文）は数えない
    trimmed=${line#"${line%%[![:space:]]*}"}
    case "$trimmed" in
        windows-gate:*)
            n_gate=$((n_gate + 1))
            gate=$trimmed
            ;;
    esac
done
IFS=$oldifs

if [ "$n_gate" -eq 0 ]; then
    echo "release の本文に windows-gate: の行が無い（installer の build/win の試験で ots・admin・firstedge・dns・ai を撃ち、合格の行を書いてから昇格する）"
    exit 1
fi
if [ "$n_gate" -ne 1 ]; then
    echo "release の本文に windows-gate: の行が ${n_gate} 本ある（撃ち直したら行を置き換えて 1 本だけにする）"
    exit 1
fi

rest=${gate#windows-gate:}
v=''
exe=''
sha=''
shapes=''
installer=''
cli=''
at=''
seen=' '
first=1
oldifs=$IFS
IFS=' 	'
for tok in $rest; do
    if [ "$first" -eq 1 ]; then
        first=0
        v=$tok
        continue
    fi
    case "$tok" in
        *=*) ;;
        *)
            echo "windows-gate の行に key=value でない語がある: '${tok}'"
            exit 1
            ;;
    esac
    key=${tok%%=*}
    val=${tok#*=}
    case "$seen" in
        *" $key "*)
            echo "windows-gate の行に ${key}= が 2 度ある"
            exit 1
            ;;
    esac
    seen="$seen$key "
    case "$key" in
        exe) exe=$val ;;
        sha256) sha=$val ;;
        shapes) shapes=$val ;;
        installer) installer=$val ;;
        cli) cli=$val ;;
        at) at=$val ;;
        *)
            echo "windows-gate v3 に無い鍵: '${key}'（形を広げるなら版を上げる）"
            exit 1
            ;;
    esac
done
IFS=$oldifs

if [ "$v" = v1 ] || [ "$v" = v2 ]; then
    echo "windows-gate の版が ${v}（会員の既定の道 ai の形の無い古い行）: v3 の 5 形（ots・admin・firstedge・dns・ai）で撃ち直す"
    exit 1
fi
if [ "$v" != v3 ]; then
    echo "windows-gate の版が v3 でない: '${v}'"
    exit 1
fi
for k in exe sha256 shapes installer cli at; do
    case "$k" in
        exe) _v=$exe ;; sha256) _v=$sha ;; shapes) _v=$shapes ;;
        installer) _v=$installer ;; cli) _v=$cli ;; at) _v=$at ;;
    esac
    if [ -z "$_v" ]; then
        echo "windows-gate の行に ${k}= が無い（または空）"
        exit 1
    fi
done

case "$installer" in
    *[!0-9a-fA-F]*)
        echo "windows-gate の installer= が 16 進でない: '${installer}'"
        exit 1
        ;;
esac
if [ "${#installer}" -lt 7 ]; then
    echo "windows-gate の installer= が 7 桁未満: '${installer}'"
    exit 1
fi

# at= は UTC の ISO8601（秒・小数秒は任意・末尾 Z か +00:00）
at_core=$at
case "$at_core" in
    *Z) at_core=${at_core%Z} ;;
    *+00:00) at_core=${at_core%+00:00} ;;
    *)
        echo "windows-gate の at= が UTC でない（末尾 Z か +00:00）: '${at}'"
        exit 1
        ;;
esac
case "$at_core" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9] \
    | [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9] \
    | [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]T[0-9][0-9]:[0-9][0-9]:[0-9][0-9].[0-9]*)
        case "${at_core#*T??:??:??.}" in
            "$at_core") ;;
            *[!0-9]*)
                echo "windows-gate の at= の小数秒が数字でない: '${at}'"
                exit 1
                ;;
        esac
        ;;
    *)
        echo "windows-gate の at= が ISO8601 でない: '${at}'"
        exit 1
        ;;
esac

# --- ② exe の名が版の物 ----------------------------------------------------
if [ "$exe" != "$WANT_EXE" ]; then
    echo "windows-gate の exe= が版の物でない: '${exe}'（この版は ${WANT_EXE}。別の版の合格を持ち込まない）"
    exit 1
fi

# --- ③ sha256 が SUMS の exe の行と同じ ------------------------------------
if ! is_hex64 "$sha"; then
    echo "windows-gate の sha256= が 64 桁の 16 進でない: '${sha}'"
    exit 1
fi
sums_exe=''
n_exe=0
oldifs=$IFS
IFS='
'
for line in $sums; do
    line=${line%"$CR"}
    [ -n "$line" ] || continue
    hash=${line%%  *}
    fname=${line#*  }
    [ "$hash" != "$line" ] || continue
    if [ "$fname" = "$WANT_EXE" ]; then
        n_exe=$((n_exe + 1))
        sums_exe=$hash
    fi
done
IFS=$oldifs
if [ "$n_exe" -eq 0 ]; then
    echo "SHA256SUMS.txt に ${WANT_EXE} の行が無い（合格の sha256 を照らす相手が無い）"
    exit 1
fi
if [ "$n_exe" -ne 1 ]; then
    echo "SHA256SUMS.txt に ${WANT_EXE} の行が ${n_exe} 本ある"
    exit 1
fi
if ! is_hex64 "$sums_exe"; then
    echo "SHA256SUMS.txt の ${WANT_EXE} の hash が 64 桁の 16 進でない: '${sums_exe}'"
    exit 1
fi
if [ "$(lower_hex "$sha")" != "$(lower_hex "$sums_exe")" ]; then
    echo "windows-gate の sha256 が SHA256SUMS.txt の ${WANT_EXE} と違う（試験 ${sha} ／ release ${sums_exe}）＝別の exe で撃った合格。この exe で撃ち直す"
    exit 1
fi

# --- ④ ots・admin・firstedge・dns・ai の 5 つちょうど・全部 pass ----------
s_ots=''
s_admin=''
s_first=''
s_dns=''
s_ai=''
n_shape=0
oldifs=$IFS
IFS=','
for item in $shapes; do
    case "$item" in
        *:*) ;;
        *)
            echo "windows-gate の shapes= の項が <形>:<結果> でない: '${item}'"
            exit 1
            ;;
    esac
    name=${item%%:*}
    res=${item#*:}
    n_shape=$((n_shape + 1))
    case "$name" in
        ots)       [ -z "$s_ots" ]   || { echo "windows-gate の shapes= に ots が 2 度ある"; exit 1; }; s_ots=$res ;;
        admin)     [ -z "$s_admin" ] || { echo "windows-gate の shapes= に admin が 2 度ある"; exit 1; }; s_admin=$res ;;
        firstedge) [ -z "$s_first" ] || { echo "windows-gate の shapes= に firstedge が 2 度ある"; exit 1; }; s_first=$res ;;
        dns)       [ -z "$s_dns" ]   || { echo "windows-gate の shapes= に dns が 2 度ある"; exit 1; }; s_dns=$res ;;
        ai)        [ -z "$s_ai" ]    || { echo "windows-gate の shapes= に ai が 2 度ある"; exit 1; }; s_ai=$res ;;
        *)
            echo "windows-gate の shapes= に v3 に無い形: '${name}'（ots・admin・firstedge・dns・ai の 5 つちょうど）"
            exit 1
            ;;
    esac
done
IFS=$oldifs
for pair in "ots:$s_ots" "admin:$s_admin" "firstedge:$s_first" "dns:$s_dns" "ai:$s_ai"; do
    name=${pair%%:*}
    res=${pair#*:}
    if [ -z "$res" ]; then
        echo "windows-gate の shapes= に ${name} が無い（ots・admin・firstedge・dns・ai の 5 つとも撃つ）"
        exit 1
    fi
    if [ "$res" != pass ]; then
        echo "windows-gate の ${name} が pass でない: '${res}'（合格の 5 つが揃うまで GA にしない）"
        exit 1
    fi
done
if [ "$n_shape" -ne 5 ]; then
    echo "windows-gate の shapes= が 5 項でない（${n_shape} 項）"
    exit 1
fi

echo "windows-gate 合格: ${WANT_EXE} sha256=$(lower_hex "$sha") を ots・admin・firstedge・dns・ai の 5 形で撃った（installer=${installer} cli=${cli} at=${at}）"
exit 0
