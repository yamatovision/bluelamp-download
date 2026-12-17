# ブルーランプ ダウンロード

ブルーランプ のセットアップアプリ（Windows: `BlueLampSetup.exe` ／ Mac: `BlueLampSetup.dmg`）の公式ダウンロード置き場です。

## ダウンロード（常に最新版）

| OS | インストーラ | 導入手順 |
|---|---|---|
| **Windows** | https://github.com/yamatovision/bluelamp-download/releases/latest/download/BlueLampSetup.exe | [セットアップガイド（Windows 版）](https://bluelamp.mikoto.co.jp/setup-guide/windows/) |
| **Mac**（macOS 12 以降） | https://github.com/yamatovision/bluelamp-download/releases/latest/download/BlueLampSetup.dmg | 下記「Mac の導入手順」 |

- **SHA256（改ざん確認用・両方の指紋が入っています）**: https://github.com/yamatovision/bluelamp-download/releases/latest/download/SHA256SUMS.txt

### Windows の注意

> 現在の Windows ビルドはコード署名前のため、ダウンロード時や実行時に Windows の警告（SmartScreen）が表示されます。
> 表示された場合の進め方はセットアップガイドに画面つきで案内しています。

### Mac の導入手順

1. 上表の `BlueLampSetup.dmg` をダウンロードします。
2. ダウンロードした `BlueLampSetup.dmg` をダブルクリックして開きます。
3. 開いたウィンドウの中の **`BlueLampSetup`（ブルーランプ セットアップ）をダブルクリック**します。
   ※ アプリケーションフォルダへのコピーは不要です。セットアップ用のアプリなので、そのまま実行してください。
4. あとは画面とターミナルの案内どおりに進めれば導入が完了します。

> Mac 版は Apple の公証（notarization）済みで、Developer ID（MIKOTO, K.K.）で署名されています。
> そのため Windows のような「開発元を確認できません」の警告は出ません。
> Intel Mac・Apple シリコン Mac のどちらにも対応しています（ユニバーサルバイナリ）。

### 指紋（SHA256）の確認方法

`SHA256SUMS.txt` には `BlueLampSetup.exe` と `BlueLampSetup.dmg` の 2 行が入っています。
ダウンロードしたファイルの指紋が、その行の値と一致することを確認してください。

- **Windows（PowerShell）**: `Get-FileHash .\BlueLampSetup.exe -Algorithm SHA256`
- **Mac（ターミナル）**: `shasum -a 256 ~/Downloads/BlueLampSetup.dmg`

## 仕組み（運用者向け）

- ビルド元: `yamatovision/bluelamp-installer`（private）の `main`
- **Windows**: `.github/workflows/build-release.yml` が windows ランナー＋Inno Setup（`build/build.ps1`）でビルドし、このリポジトリの Release（tag: `build-<sha7>`）として公開します
  - トリガー: 毎日 06:17 JST（実際の発火は 1.5〜2 時間遅れる）の自動検知で **pre-release**（`build-<sha7>`・Latest にしない）を作る／手動 `gh workflow run build-release -R yamatovision/bluelamp-download`
  - **GA（`releases/latest`）への昇格は `.github/workflows/promote-release.yml` の dispatch でだけ行う**（検証した sha を `gh workflow run promote-release -R yamatovision/bluelamp-download -f tag=build-<sha7>`）。以前の「GA を止めるための placeholder 前置」は不要（板 #936 系統⑤③）
  - **GA の前に installer の `build/win` の試験（会社の Windows の形＝別の管理者で OTS 昇格・本人が管理者・初めての Edge で招待→AI 起動まで＋会社の網＝Windows は名前を引けて WSL の中だけ引けない形＋会員の既定の道＝AI の道で券の AI が答える形）を撃ち、合格の 1 行 `windows-gate: v3 … shapes=ots:pass,admin:pass,firstedge:pass,dns:pass,ai:pass …` を pre-release の本文に書く**。`promote-release.yml` は `.github/scripts/assert-windows-gate.sh` でその行（exe の名・SHA256SUMS の exe と同じ sha256・5 形とも pass）を確かめ、無ければ赤で止まる。dns の無い v1 の行・ai の無い v2 の行も赤（BizBoost 版も同じ段を通る・箱 n=6450／n=6460／n=6782）
- **Mac**: `build-release.yml` が exe と同じ installer の commit で `release-macos.yml` を呼び、dmg をビルド・署名・公証・staple して `mac-<sha7>` タグの pre-release にしてから、exe と一緒に `build-<sha7>` の pre-release へ載せます（同じ commit の `mac-<sha7>` が既に在れば作り直さない）。`release-macos.yml` は手動 dispatch でも単独で撃てます。GA へは `promote-release.yml` で昇格させます
- **BizBoost 版も同じ 3 本で出す**（箱 n=6105）: 3 本は `workflow_call`（入力 `brand`）でも呼べ、`mikoto-co-jp/bizboost-download` は `uses: yamatovision/bluelamp-download/.github/workflows/<f>.yml@main` で呼ぶだけ（写しを持たない）。版で違う値（成果物の名前・署名の表示名・URL・出す先のリポ）は `.github/scripts/brand.sh` の表だけが持ち、版と出す先のリポの組もそこで固定する。秘密は呼ぶ側のリポに置いたまま明示で渡す。一時 keychain のパスワードは秘密に置かず job の中で作る
- 認証: installer リポの read-only deploy key（Secret `INSTALLER_DEPLOY_KEY`）のみ。ソースコードは公開されません（公開されるのはビルド済みのインストーラと SHA256 のみ）

> 配布物まわりの現在地・既知の罠は `docs/handoff-707-655s2-2026-09-10.md` にまとめてあります。
