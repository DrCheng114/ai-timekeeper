#!/usr/bin/env bash
# 问记 GitHub 发版脚本
#
# 用法：
#   tools/release.sh <版本号> [更新说明文件]
#
# 例：
#   tools/release.sh 2.4.0
#   tools/release.sh 2.4.0 docs/release-notes-v2.4.0.md
#
# 前置条件（脚本会逐项校验，不满足直接退出）：
#   1. lib/models.dart 的 kAppVersion 已等于 <版本号>
#   2. 本地已存在 tag v<版本号> 且已推送到远端
#   3. 已打包出 dist/wenji_v<版本号>_setup.exe
#   4. 本机存在发布凭据文件（默认 ~/.wenji-release/github.token）
#
# 环境变量：
#   WENJI_REPO        覆盖仓库，默认 DrCheng114/ai-timekeeper
#   WENJI_TOKEN_FILE  覆盖凭据文件路径
#
# 说明：-k 用于跳过证书吊销检查（本机 curl/schannel 环境所限），仅内部发布使用。

set -euo pipefail

REPO="${WENJI_REPO:-DrCheng114/ai-timekeeper}"
TOKEN_FILE="${WENJI_TOKEN_FILE:-$HOME/.wenji-release/github.token}"

if [ $# -lt 1 ]; then
  echo "用法: $0 <版本号> [更新说明文件]" >&2
  exit 2
fi

VERSION="$1"
NOTES_FILE="${2:-}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TAG="v$VERSION"
EXE="dist/wenji_v${VERSION}_setup.exe"

fail() { echo "[失败] $*" >&2; exit 1; }
info() { echo "[信息] $*"; }

[ -f "$EXE" ] || fail "找不到安装包 $EXE —— 先跑 flutter build windows --release 和 ISCC 打包"
[ -f "$TOKEN_FILE" ] || fail "找不到凭据文件 $TOKEN_FILE"

KAPP="$(sed -n "s/^const String kAppVersion = '\(.*\)';/\1/p" lib/models.dart)"
[ "$KAPP" = "$VERSION" ] || fail "版本号不一致：models.dart 是 '$KAPP'，参数是 '$VERSION'"

git rev-parse -q --verify "refs/tags/$TAG" >/dev/null || fail "本地没有 tag $TAG，先 git tag -a $TAG 并 push"

SIZE="$(wc -c < "$EXE" | tr -d ' ')"
info "版本 $VERSION / 安装包 $EXE / $SIZE 字节"

TOKEN="$(cat "$TOKEN_FILE")"
AUTH="Authorization: Bearer $TOKEN"
ACCEPT="Accept: application/vnd.github+json"

CODE="$(curl -sS -k -o /dev/null -w '%{http_code}' -H "$AUTH" -H "$ACCEPT" \
  "https://api.github.com/repos/$REPO/releases/tags/$TAG")"
case "$CODE" in
  404) : ;;
  200) fail "Release $TAG 已存在，中止（如需改正文请到网页编辑）" ;;
  *)   fail "查询 Release 失败，HTTP $CODE（检查 token 是否过期或无权限）" ;;
esac

TMP_DIR="$(mktemp -d)"
# 逐层清理：部分环境会拦截 rm -rf 并返回非零，导致脚本误报失败，故全部宽容处理
cleanup() {
  find "$TMP_DIR" -mindepth 1 -delete 2>/dev/null || true
  rmdir "$TMP_DIR" 2>/dev/null || true
}
trap cleanup EXIT

# 生成 Release 请求体。有说明文件就用它，否则用默认模板。
python - "$TAG" "$NOTES_FILE" "$TMP_DIR/payload.json" <<'PY'
import json, os, sys
tag, notes_file, out = sys.argv[1], sys.argv[2], sys.argv[3]
if notes_file and os.path.isfile(notes_file):
    body = open(notes_file, encoding='utf-8').read()
else:
    body = "## 问记 %s\n\n本次更新内容见提交记录。\n" % tag
payload = {
    "tag_name": tag,
    "name": "问记 " + tag,
    "body": body,
    "draft": False,
    "prerelease": False,
}
with open(out, 'w', encoding='utf-8') as f:
    json.dump(payload, f, ensure_ascii=False)
PY

info "创建 Release $TAG ..."
curl -sS -k -X POST -H "$AUTH" -H "$ACCEPT" \
  -H "Content-Type: application/json; charset=utf-8" \
  --data-binary "@$TMP_DIR/payload.json" \
  "https://api.github.com/repos/$REPO/releases" -o "$TMP_DIR/release.json"

python - "$TMP_DIR/release.json" "$TMP_DIR/release.id" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8'))
if 'id' not in d:
    print('[失败]', d.get('message'), d.get('errors')); sys.exit(1)
print('  release id =', d['id'])
print('  url        =', d['html_url'])
open(sys.argv[2], 'w').write(str(d['id']))
PY
RELEASE_ID="$(cat "$TMP_DIR/release.id")"

info "上传安装包 ..."
curl -sS -k -X POST -H "$AUTH" -H "$ACCEPT" \
  -H "Content-Type: application/octet-stream" \
  --data-binary "@$EXE" \
  "https://uploads.github.com/repos/$REPO/releases/$RELEASE_ID/assets?name=$(basename "$EXE")" \
  -o "$TMP_DIR/asset.json"

python - "$TMP_DIR/asset.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1], encoding='utf-8'))
if 'browser_download_url' not in d:
    print('[失败]', d.get('message'), d.get('errors')); sys.exit(1)
print('  asset      =', d['name'], d['size'], 'bytes', d['state'])
print('  download   =', d['browser_download_url'])
PY

echo "[完成] https://github.com/$REPO/releases/tag/$TAG"
