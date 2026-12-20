#!/bin/sh
# Dashu Web 终端安装入口（公开 Release，无需 GitHub 认证）
set -eu

REPO="dinner3000/dashu-installer"
DEFAULT_TARGET_DIR="${HOME}/AshareDashu-web"
WEB_DEFAULT_VERSION="web-v0.2.29"

log() { printf '[installer-web] %s\n' "$1" >&2; }
fail() { printf '错误 [%s]: %s\n' "$1" "$2" >&2; exit 1; }

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || fail "CMD_MISSING" "未检测到 $1"
}

sha256_file() {
  python3 - "$1" <<'PY'
import hashlib, sys
h = hashlib.sha256()
with open(sys.argv[1], "rb") as f:
    for chunk in iter(lambda: f.read(1024 * 1024), b""):
        h.update(chunk)
print(h.hexdigest())
PY
}

main() {
  TARGET_DIR="$DEFAULT_TARGET_DIR"
  VERSION="$WEB_DEFAULT_VERSION"
  BUNDLE_FILE=""
  CLI_VERSION=""
  CLI_BUNDLE=""
  BACKUP_CONFIG=""
  INNER_SKIP_DATA=0
  INNER_RAW_MODE=""
  INNER_RAW_TAG=""
  INNER_ARCHIVE=""
  INNER_ENV=""

  n=$#
  while [ $n -gt 0 ]; do
    arg="$1"; shift; n=$((n - 1))
    case "$arg" in
      --dir) [ $n -gt 0 ] || fail "ARG_MISSING" "--dir 缺少参数"; TARGET_DIR="$1"; shift; n=$((n - 1)) ;;
      --dir=*) TARGET_DIR="${arg#*=}" ;;
      --version) [ $n -gt 0 ] || fail "ARG_MISSING" "--version 缺少参数"; VERSION="$1"; shift; n=$((n - 1)) ;;
      --version=*) VERSION="${arg#*=}" ;;
      --bundle) [ $n -gt 0 ] || fail "ARG_MISSING" "--bundle 缺少参数"; BUNDLE_FILE="$1"; shift; n=$((n - 1)) ;;
      --bundle=*) BUNDLE_FILE="${arg#*=}" ;;
      --cli-version) [ $n -gt 0 ] || fail "ARG_MISSING" "--cli-version 缺少参数"; CLI_VERSION="$1"; shift; n=$((n - 1)) ;;
      --cli-version=*) CLI_VERSION="${arg#*=}" ;;
      --cli-bundle) [ $n -gt 0 ] || fail "ARG_MISSING" "--cli-bundle 缺少参数"; CLI_BUNDLE="$1"; shift; n=$((n - 1)) ;;
      --cli-bundle=*) CLI_BUNDLE="${arg#*=}" ;;
      --backup-config) [ $n -gt 0 ] || fail "ARG_MISSING" "--backup-config 缺少参数"; BACKUP_CONFIG="$1"; shift; n=$((n - 1)) ;;
      --backup-config=*) BACKUP_CONFIG="${arg#*=}" ;;
      --skip-data) INNER_SKIP_DATA=1 ;;
      --skip-raw-update) INNER_RAW_MODE="--skip-raw-update" ;;
      --update-raw) INNER_RAW_MODE="--update-raw" ;;
      --raw-tag) [ $n -gt 0 ] || fail "ARG_MISSING" "--raw-tag 缺少参数"; INNER_RAW_TAG="$1"; shift; n=$((n - 1)) ;;
      --raw-tag=*) INNER_RAW_TAG="${arg#*=}" ;;
      --archive) [ $n -gt 0 ] || fail "ARG_MISSING" "--archive 缺少参数"; INNER_ARCHIVE="$1"; shift; n=$((n - 1)) ;;
      --archive=*) INNER_ARCHIVE="${arg#*=}" ;;
      --env) [ $n -gt 0 ] || fail "ARG_MISSING" "--env 缺少参数"; INNER_ENV="$1"; shift; n=$((n - 1)) ;;
      --env=*) INNER_ENV="${arg#*=}" ;;
      --non-interactive) ;;
      *) fail "ARG_UNSUPPORTED" "未知参数: $arg" ;;
    esac
  done

  require_cmd python3
  require_cmd tar
  [ -n "$BUNDLE_FILE" ] || require_cmd curl
  [ "$(uname -s)" = "Linux" ] || [ "$(uname -s)" = "Darwin" ] || fail "PLATFORM_UNSUPPORTED" "仅支持 Linux/macOS"

  if [ -n "$BUNDLE_FILE" ]; then
    [ -f "$BUNDLE_FILE" ] || fail "BUNDLE_NOT_FOUND" "Web 包不存在: $BUNDLE_FILE"
  fi
  if [ -n "$CLI_BUNDLE" ]; then
    [ -f "$CLI_BUNDLE" ] || fail "CLI_BUNDLE_NOT_FOUND" "CLI 包不存在: $CLI_BUNDLE"
  fi

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t 'dashu-web')"
  trap 'rm -rf "$TMP_DIR"' EXIT INT TERM

  if [ -n "$BUNDLE_FILE" ]; then
    WEB_ARCHIVE="$BUNDLE_FILE"
  else
    case "$VERSION" in web-*) ;; *) VERSION="web-${VERSION}" ;; esac
    WEB_ASSET="dashu-web-${VERSION#web-}.tar.gz"
    WEB_URL="https://github.com/${REPO}/releases/download/${VERSION}/${WEB_ASSET}"
    WEB_ARCHIVE="$TMP_DIR/$WEB_ASSET"
    log "下载 Web 包 ${VERSION}…"
    curl -fL "$WEB_URL" -o "$WEB_ARCHIVE" || fail "DOWNLOAD_FAILED" "下载 Web 包失败"
  fi

  mkdir -p "$TMP_DIR/web"
  tar -xzf "$WEB_ARCHIVE" -C "$TMP_DIR/web" || fail "EXTRACT_FAILED" "Web 包解压失败"
  META="$TMP_DIR/web/web-release.json"
  [ -f "$META" ] || fail "BUNDLE_CORRUPTED" "缺少 web-release.json"
  for required in \
    "$META" \
    "$TMP_DIR/web/DashuWeb/manage.py" \
    "$TMP_DIR/web/DashuWeb/deploy/install-web.sh" \
    "$TMP_DIR/web/DashuWeb/deploy/compose.release.yml"; do
    [ -f "$required" ] || fail "BUNDLE_CORRUPTED" "Web 包缺少发布所需文件: ${required#$TMP_DIR/web/}"
  done

  MANIFEST_CLI_VERSION=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli_version"])' "$META")
  MANIFEST_CLI_ASSET=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli_asset"])' "$META")
  MANIFEST_CLI_SHA=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["cli_sha256"])' "$META")
  [ -n "$CLI_VERSION" ] || CLI_VERSION="$MANIFEST_CLI_VERSION"

  if [ -n "$CLI_BUNDLE" ]; then
    CLI_ARCHIVE="$CLI_BUNDLE"
  else
    CLI_URL="https://github.com/${REPO}/releases/download/${CLI_VERSION}/${MANIFEST_CLI_ASSET}"
    CLI_ARCHIVE="$TMP_DIR/$MANIFEST_CLI_ASSET"
    log "下载固定 CLI 运行时 ${CLI_VERSION}…"
    curl -fL "$CLI_URL" -o "$CLI_ARCHIVE" || fail "CLI_DOWNLOAD_FAILED" "下载 CLI 包失败"
  fi
  ACTUAL=$(sha256_file "$CLI_ARCHIVE")
  [ "$ACTUAL" = "$MANIFEST_CLI_SHA" ] || fail "CLI_SHA_MISMATCH" "CLI 包 SHA256 不匹配"

  EXISTING_PROD=0
  if [ -d "$TARGET_DIR" ] && [ -n "$(ls -A "$TARGET_DIR" 2>/dev/null)" ]; then
    [ -f "$TARGET_DIR/.env" ] || fail "TARGET_INCOMPLETE" "目标目录非空但缺少 .env；拒绝覆盖无法识别的旧根"
    OLD_ENV=$(python3 "$TMP_DIR/web/DashuWeb/deploy/render_public_ingress.py" \
      get-env "$TARGET_DIR/.env" DASHU_ENV_NAME 2>/dev/null | tr '[:lower:]' '[:upper:]')
    case "$OLD_ENV" in
      PROD) EXISTING_PROD=1 ;;
      UAT|DEV) ;;
      *) fail "TARGET_ENV_UNKNOWN" "旧根 DASHU_ENV_NAME 无法识别；拒绝按全新根覆盖" ;;
    esac
  fi

  set --
  [ "$INNER_SKIP_DATA" -eq 1 ] && set -- "$@" --skip-data
  [ -n "$INNER_RAW_MODE" ] && set -- "$@" "$INNER_RAW_MODE"
  [ -n "$INNER_RAW_TAG" ] && set -- "$@" --raw-tag "$INNER_RAW_TAG"
  [ -n "$INNER_ARCHIVE" ] && set -- "$@" --archive "$INNER_ARCHIVE"
  [ -n "$INNER_ENV" ] && set -- "$@" --env "$INNER_ENV"

  if [ "$EXISTING_PROD" -eq 1 ]; then
    if [ -n "$INNER_ENV" ] && [ "$(printf '%s' "$INNER_ENV" | tr '[:lower:]' '[:upper:]')" != "PROD" ]; then
      fail "PROD_ENV_CONFLICT" "已有 PROD 根不能使用非 PROD 的 --env"
    fi
    [ -n "$BACKUP_CONFIG" ] || fail "PROD_BACKUP_CONFIG" "已有 PROD 升级必须提供 --backup-config 绝对路径"
    case "$BACKUP_CONFIG" in
      /*) ;;
      *) fail "PROD_BACKUP_CONFIG" "--backup-config 必须是绝对路径" ;;
    esac
    [ -f "$BACKUP_CONFIG" ] || fail "BACKUP_CONFIG_NOT_FOUND" "备份配置不存在: $BACKUP_CONFIG"
    require_cmd age
    for required in \
      dashu_backup/upgrade.py dashu_backup/create.py dashu_backup/guard.py \
      dashu_backup/lifecycle.py dashu_web/core/cron_utils.py; do
      [ -f "$TMP_DIR/web/DashuWeb/$required" ] || \
        fail "UPGRADE_RUNTIME_MISSING" "Web 包缺少升级所需模块: $required"
    done
    (cd "$TMP_DIR/web/DashuWeb" && PYTHONPATH=. python3 -c \
      'import yaml, dashu_backup.upgrade, dashu_web.core.cron_utils' >/dev/null 2>&1) || \
      fail "UPGRADE_RUNTIME_MISSING" "暂存升级运行器不可导入（需要 Python、PyYAML 与 Web 模块）"

    UPGRADE_ROOT=$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "$TARGET_DIR")
    UPGRADE_WEB=$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "$WEB_ARCHIVE")
    UPGRADE_CLI=$(python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "$CLI_ARCHIVE")
    log "检测到已有 PROD 根；由单一升级控制器执行备份、停服交接和启动…"
    set +e
    (cd "$TMP_DIR/web/DashuWeb" && PYTHONPATH=. python3 -m dashu_backup.upgrade run \
      --root "$UPGRADE_ROOT" --config "$BACKUP_CONFIG" \
      --web-archive "$UPGRADE_WEB" --cli-archive "$UPGRADE_CLI" \
      --web-release "$META" -- "$@")
    STATUS=$?
    set -e
    exit "$STATUS"
  else
    mkdir -p "$TARGET_DIR"
    log "解压 CLI 运行时…"
    tar -xzf "$CLI_ARCHIVE" -C "$TARGET_DIR"
    log "解压 Web 包…"
    tar -xzf "$WEB_ARCHIVE" -C "$TARGET_DIR"
  fi

  INNER="$TARGET_DIR/DashuWeb/deploy/install-web.sh"
  [ -f "$INNER" ] || fail "BUNDLE_CORRUPTED" "缺少 $INNER"
  chmod +x "$INNER" 2>/dev/null || true

  log "移交内层安装脚本…"
  cd "$TARGET_DIR"
  set +e
  if (: > /dev/tty) 2>/dev/null; then
    "$INNER" "$@" < /dev/tty
    STATUS=$?
  else
    "$INNER" "$@"
    STATUS=$?
  fi
  set -e
  exit "$STATUS"
}

main "$@"
