# 本番（Google Cloud）への置き方

`design/07_本番の構成.md` の構成を、Google Cloud のプロジェクト `chuocity-election` に置くためのスクリプトとメモです。

- サイト：Firebase Hosting（静的。https://chuocity-election.web.app ）
- MCP：Cloud Run のサービス `chuocity-mcp`（東京 asia-northeast1）。同じドメインの `/mcp` から Firebase Hosting の rewrite で転送
- イメージ：Artifact Registry `asia-northeast1-docker.pkg.dev/chuocity-election/chuocity/chuocity-mcp:<版>`
- 公開するのは、運営者が中身を確かめて OK した版だけです

## ファイル

| ファイル | 中身 |
|---|---|
| `build_image.sh` | MCP のイメージを Cloud Build で作り、Artifact Registry に置く |
| `cloudbuild.yaml` | Cloud Build の手順（`mcp/Dockerfile` でイメージを作る） |
| `.gcloudignore` | Cloud Build に上げるものを絞る（`mcp/` の 3 つと公開用 SQLite だけ） |
| `site_deploy.sh` | サイト（`ui/site_v1/dist`）を Firebase Hosting に出す |
| `firebase.json` | Hosting の設定（`/mcp` の rewrite・リダイレクト・キャッシュ） |
| `firebase.preview.json` | プレビューのチャンネル用（rewrite なし） |
| `test_private.py` | 認証つきの Cloud Run（公開前の版）に `mcp/test_client.py` と同じ呼び出しを流す |
| `logmetric_mcp_tool_calls.yaml` | Cloud Logging のログベースの指標：MCP の道具の呼び出し数（道具・エラーの有無ごと。引数・IP は入れない） |

## 最初に 1 回だけ：ビルド専用のアカウント

Cloud Build は、MCP の実行アカウントとは別の、ビルド専用のサービスアカウントで動かします（MCP 側には権限を持たせない）。

```
gcloud iam service-accounts create chuocity-build --project=chuocity-election --display-name="chuocity build (Cloud Build)"
gcloud projects add-iam-policy-binding chuocity-election --condition=None \
  --member=serviceAccount:chuocity-build@<プロジェクト ID>.iam.gserviceaccount.com --role=roles/cloudbuild.builds.builder
```

- 組織のポリシーで Compute の既定のアカウントに役割が付かないため、既定のままの `gcloud builds submit` は権限不足で止まります
- 組織のポリシーでドメインの制限があるため、`--allow-unauthenticated`（allUsers に invoker を付ける）は通りません。代わりに `--no-invoker-iam-check` で誰でも呼べるようにします

## イメージを作る

```
deploy/build_image.sh r20261209
deploy/build_image.sh r20261211b r20261211   # コードだけ直した時：タグと SQLite の版を分ける
```

- `build/public_<版>.sqlite`（`db/export_sqlite.py` が確かめを全部通した時だけ作るもの）が要ります。SQLite はこのリポジトリには入れていません
- `mcp/` の 3 つ（Dockerfile・server.py・requirements.txt）・SQLite・`.dockerignore`・`cloudbuild.yaml` だけを一時のフォルダに写し、上げるファイルの一覧が想定と同じ時だけ上げます
- 上げた元（tgz）はイメージができたら消します。Dockerfile の中で `server.py --self-check` が通らないとイメージはできません

## Cloud Run に置く

初めて：

```
gcloud run deploy chuocity-mcp --project=chuocity-election --region=asia-northeast1 \
  --image=asia-northeast1-docker.pkg.dev/chuocity-election/chuocity/chuocity-mcp:r20261209 \
  --service-account=<プロジェクト番号>-compute@developer.gserviceaccount.com \
  --no-allow-unauthenticated --max-instances=2 --min-instances=0 --concurrency=20 --cpu=1 --memory=1Gi \
  --cpu-boost --timeout=30 --tag=r20261209 --set-env-vars=SITE_URL=https://chuocity-election.web.app
```

2 回目から（新しい版はトラフィック 0% で置き、版の URL で確かめる）：

```
gcloud run deploy chuocity-mcp --project=chuocity-election --region=asia-northeast1 \
  --image=asia-northeast1-docker.pkg.dev/chuocity-election/chuocity/chuocity-mcp:r20261210 \
  --no-traffic --tag=r20261210
python -X utf8 mcp/test_client.py https://r20261210---chuocity-mcp-<…>.a.run.app/mcp
```

## 公開する（運営者の OK の後だけ）

```
# 1. MCP を誰でも呼べるようにする（初回だけ）
gcloud run services update chuocity-mcp --project=chuocity-election --region=asia-northeast1 --no-invoker-iam-check

# 2. トラフィックを新しい版へ
gcloud run services update-traffic chuocity-mcp --project=chuocity-election --region=asia-northeast1 --to-tags=r20261210=100

# 3. サイトを出す（ui/site_v1/dist を deploy/_public に写してから firebase deploy）
deploy/site_deploy.sh deploy
```

- `site_deploy.sh stage` は写すだけで出しません。`deploy/_public` は git に入れません
- `/mcp` の rewrite は、Cloud Run を誰でも呼べる状態でないと通りません（Hosting は認証を付けずに呼ぶ）。なので 1 が先です
- 戻す：`gcloud run services update-traffic … --to-revisions=<前のリビジョン>=100`／`firebase hosting:rollback`

## アクセスの集計

- サイト：Google アナリティクス 4。測定 ID は `ui/site_v1/site.config.json` の `ga4_measurement_id` の 1 か所（空なら何も入れない）。広告の機能（Google シグナル・広告のパーソナライズ）は使いません
- MCP：`mcp/server.py` が道具の呼び出しごとに標準出力へ JSON を 1 行出します（道具の名前・返した件数・エラーの有無と種類・応答時間・データの版。引数・IP・ヘッダーは書かない）。数えるのはログベースの指標：

```
gcloud logging metrics create mcp_tool_calls --project=chuocity-election --config-from-file=deploy/logmetric_mcp_tool_calls.yaml
```

## キャッシュ

- HTML・`data/*.json`・`/` で終わるパス：`Cache-Control: no-cache`
- CSS・JS は `ui/site_v1/tools/render.mjs` が `assets/v/<中身のハッシュ10桁>/` に置くので、`assets/v/**` は 1 年 immutable
- headers は `firebase.json` と `firebase.preview.json` の両方に同じものを書きます

## 更新の決まり

- 公約の原文の削除の申し出があった時は、サイトと MCP を同時に出し直します（どちらも同じビュー `site.v_pledge_text` の同じ判定から作るので、削除のリストは `pub.pledge_notice` の 1 か所）
- 投票日には候補者の情報を更新しません（サイト・MCP とも、その日は切り替えない）

## 公開を止める時

Firebase Hosting を無効に → Cloud Run を消す → Artifact Registry のイメージを消す → 予算のアラートを消す。
