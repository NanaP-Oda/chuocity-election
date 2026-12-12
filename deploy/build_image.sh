#!/usr/bin/env bash
# MCP のイメージを Cloud Build で作り、Artifact Registry に置く（この PC に docker は無い）
# 使い方（Git Bash。どこからでも）: deploy/build_image.sh r20261209
#   コードだけ直して同じデータで作り直す時は、タグと SQLite の版を分ける: deploy/build_image.sh r20261211b r20261211
#   - build/public_<版>.sqlite が要る（db/export_sqlite.py が checks を全部通した時だけ作るもの）
#   - 上げるのは mcp/ の 3 つ・その SQLite・.dockerignore・cloudbuild.yaml だけ
#     （一時のフォルダに写してから上げる。上げる前に一覧を出し、余計なものがあれば止まる）
set -euo pipefail
PROJECT=chuocity-election
REGION=asia-northeast1
# ビルドを動かすアカウント。既定（Compute の既定のアカウント）は組織の決まりで権限を持たないので、ビルド専用のものを使う
# （作り方は deploy/README.md の「最初に 1 回だけ」。Cloud Run の実行アカウントとは分けて、MCP 側には権限を持たせない）
BUILD_SA="${BUILD_SA:-chuocity-build@${PROJECT}.iam.gserviceaccount.com}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
VER="${1:?版を指定（例 r20261209）}"
DBVER="${2:-$VER}"
for v in "$VER" "$DBVER"; do [[ "$v" =~ ^r[0-9]{8}[a-z0-9]*$ ]] || { echo "版の形が違う: $v" >&2; exit 1; }; done
DB="build/public_${DBVER}.sqlite"
[ -f "$ROOT/$DB" ] || { echo "無い: $ROOT/$DB" >&2; exit 1; }

winpath() { cygpath -w "$1" 2>/dev/null || echo "$1"; }

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE" "$STAGE.log"' EXIT
mkdir -p "$STAGE/mcp" "$STAGE/build"
cp "$ROOT/mcp/Dockerfile" "$ROOT/mcp/server.py" "$ROOT/mcp/requirements.txt" "$STAGE/mcp/"
cp "$ROOT/$DB" "$STAGE/build/"
cp "$ROOT/.dockerignore" "$STAGE/"
cp "$ROOT/deploy/cloudbuild.yaml" "$ROOT/deploy/.gcloudignore" "$STAGE/"

# 上げるファイルの一覧を確かめる（gcloud が .gcloudignore を当てた後の一覧。.gcloudignore 自身は上がらない）
LIST="$(gcloud meta list-files-for-upload "$(winpath "$STAGE")" | sed -e 's/\r$//' -e 's#\\#/#g' | sort)"
EXPECT="$(printf '%s\n' .dockerignore "$DB" cloudbuild.yaml mcp/Dockerfile mcp/requirements.txt mcp/server.py | sort)"
echo "== 上げるファイル =="; echo "$LIST"
if [ "$LIST" != "$EXPECT" ]; then
  echo "一覧が想定と違うので止める" >&2
  diff <(echo "$EXPECT") <(echo "$LIST") >&2 || true
  exit 1
fi

gcloud builds submit "$(winpath "$STAGE")" \
  --project="$PROJECT" --region="$REGION" \
  --default-buckets-behavior=regional-user-owned-bucket \
  --service-account="projects/${PROJECT}/serviceAccounts/${BUILD_SA}" \
  --config="$(winpath "$STAGE/cloudbuild.yaml")" \
  --substitutions="_TAG=${VER},_DB_FILE=${DB}" 2>&1 | tee "$STAGE.log"

# Cloud Build に上げた元の tgz（公開用 SQLite が入っている）は、イメージができたら消す（Cloud Storage を置き場にしない）
SRC_TGZ="$(grep -o 'gs://[^]]*\.tgz' "$STAGE.log" | head -1 || true)"
[ -n "$SRC_TGZ" ] && gcloud storage rm "$SRC_TGZ" --quiet
rm -f "$STAGE.log"

gcloud artifacts docker images describe \
  "${REGION}-docker.pkg.dev/${PROJECT}/chuocity/chuocity-mcp:${VER}" \
  --format='value(image_summary.fully_qualified_digest)'
