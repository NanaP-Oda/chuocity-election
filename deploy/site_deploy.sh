#!/usr/bin/env bash
# サイト（ui/site_v1/dist）を Firebase Hosting に出す。**運営者の OK の後だけ**（design/07 §4 の 6）
# 使い方（Git Bash）:
#   deploy/site_deploy.sh stage    dist を deploy/_public に写すだけ（出さない）
#   deploy/site_deploy.sh deploy   写して本番チャンネルに出す（運営者の OK の後だけ）
# - firebase.json の public はこのフォルダの中にしか置けない（firebase-tools の決まり）ので、dist を _public に写してから出す。
#   写した時点の中身が出るので、別の作業が dist を作り直している最中でも、出る中身がぶれない
# - firebase CLI はログインせず、gcloud の ADC（運営者の Google アカウント）で動かす。ADC には課金先（quota project）が
#   入っていないので、GOOGLE_CLOUD_QUOTA_PROJECT をこのコマンドの間だけ付ける
set -euo pipefail
PROJECT=chuocity-election
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MODE="${1:-stage}"
SRC="$ROOT/ui/site_v1/dist"
DST="$ROOT/deploy/_public"
[ -f "$SRC/index.html" ] || { echo "dist が無い: $SRC（先に ui/site_v1/tools/build.py）" >&2; exit 1; }

rm -rf "$DST"
cp -r "$SRC" "$DST"
echo "写した: $(find "$DST" -type f | wc -l) ファイル、$(du -sh "$DST" | cut -f1)"

case "$MODE" in
  stage) echo "（stage だけ。出していない）" ;;
  deploy)
    cd "$ROOT/deploy"
    GOOGLE_CLOUD_QUOTA_PROJECT="$PROJECT" firebase deploy --only hosting --project "$PROJECT" --config firebase.json --non-interactive \
      -m "site $(date +%Y%m%d-%H%M) $(git -C "$ROOT" rev-parse --short HEAD)"
    ;;
  *) echo "stage か deploy" >&2; exit 1 ;;
esac
