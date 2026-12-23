#!/bin/sh
# Dashu 终端用户一键安装入口（macOS / Linux）
# 适用于终端用户：无需 GitHub 账号，公开直接免密下载并安装发行包。
set -eu

REPO="Dashu-Strategy/dashu-installer"
DEFAULT_TARGET_DIR="${HOME}/AshareDashu"

log() {
  printf '[installer] %s\n' "$1" >&2
}

fail() {
  printf '错误 [%s]: %s\n' "$1" "$2" >&2
  exit 1
}

# 1. 检查基础环境与依赖
check_prerequisites() {
  OS="$(uname -s)"

  case "${OS}" in
    Darwin)
      # macOS 检查 Xcode Command Line Tools
      if ! xcode-select -p >/dev/null 2>&1; then
        fail "XCODE_CLT_MISSING" "macOS 需要安装命令行开发者工具。请在终端运行 'xcode-select --install' 完成安装后再试。"
      fi
      ;;
    Linux)
      ;;
    *)
      fail "PLATFORM_UNSUPPORTED" "目前仅支持 macOS 与 Linux 系统。"
      ;;
  esac

  if [ -z "${BUNDLE_FILE}" ]; then
    command -v curl >/dev/null 2>&1 || fail "CURL_MISSING" "未检测到 curl 命令，请先安装 curl 后重试。"
  fi
  command -v tar >/dev/null 2>&1 || fail "TAR_MISSING" "未检测到 tar 命令，请先安装 tar 后重试。"
}

main() {
  TARGET_DIR="${DEFAULT_TARGET_DIR}"
  VERSION=""
  BUNDLE_FILE=""

  # 解析过滤参数，提取 --dir / --version / --bundle，其余透传
  n=$#
  while [ $n -gt 0 ]; do
    arg="$1"
    shift
    n=$((n - 1))
    case "${arg}" in
      --dir)
        [ $n -gt 0 ] || fail "ARG_MISSING" "--dir 缺少目录路径参数"
        TARGET_DIR="$1"
        shift
        n=$((n - 1))
        ;;
      --dir=*)
        TARGET_DIR="${arg#*=}"
        ;;
      --version)
        [ $n -gt 0 ] || fail "ARG_MISSING" "--version 缺少版本号参数"
        VERSION="$1"
        shift
        n=$((n - 1))
        ;;
      --version=*)
        VERSION="${arg#*=}"
        ;;
      --bundle)
        [ $n -gt 0 ] || fail "ARG_MISSING" "--bundle 缺少安装包路径参数"
        BUNDLE_FILE="$1"
        shift
        n=$((n - 1))
        ;;
      --bundle=*)
        BUNDLE_FILE="${arg#*=}"
        ;;
      *)
        set -- "$@" "${arg}"
        ;;
    esac
  done

  if [ -n "${BUNDLE_FILE}" ] && [ -n "${VERSION}" ]; then
    fail "ARG_CONFLICT" "--bundle 与 --version 不能同时指定。"
  fi

  if [ -n "${BUNDLE_FILE}" ]; then
    [ -f "${BUNDLE_FILE}" ] || fail "BUNDLE_NOT_FOUND" "本地发行包文件不存在: ${BUNDLE_FILE}"
    BUNDLE_FILE="$(CDPATH= cd -- "$(dirname -- "${BUNDLE_FILE}")" && pwd)/$(basename -- "${BUNDLE_FILE}")"
  fi

  check_prerequisites

  mkdir -p "${TARGET_DIR}"
  TARGET_DIR="$(CDPATH= cd -- "${TARGET_DIR}" && pwd)"

  if [ -n "${BUNDLE_FILE}" ]; then
    log "正在从本地发行包解包至 ${TARGET_DIR} (${BUNDLE_FILE})…"
    tar -xzf "${BUNDLE_FILE}" -C "${TARGET_DIR}"
  else
    TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t 'dashu-bundle')"
    trap 'rm -rf "${TMP_DIR}"' EXIT INT TERM

    VERSION="${VERSION:-v0.2.13}"
    BUNDLE_URL="https://github.com/${REPO}/releases/download/${VERSION}/dashu-${VERSION}.tar.gz"
    ARCHIVE_FILE="${TMP_DIR}/dashu-${VERSION}.tar.gz"
    log "正在下载 Dashu 发行包 (${VERSION})…"

    if ! curl -fL "${BUNDLE_URL}" -o "${ARCHIVE_FILE}"; then
      fail "DOWNLOAD_FAILED" "下载 Dashu 发行包失败 (${BUNDLE_URL})，请检查网络连接或版本号。"
    fi

    log "正在解包至 ${TARGET_DIR}…"
    tar -xzf "${ARCHIVE_FILE}" -C "${TARGET_DIR}"

    rm -rf "${TMP_DIR}"
    trap - EXIT INT TERM
  fi

  STRATEGY_DIR="${TARGET_DIR}/AshareDashuStrategy"
  if [ ! -f "${STRATEGY_DIR}/install.sh" ]; then
    fail "BUNDLE_CORRUPTED" "发行包解压异常，未找到 ${STRATEGY_DIR}/install.sh。"
  fi

  chmod +x "${STRATEGY_DIR}/install.sh" 2>/dev/null || true

  log "移交执行主程序安装脚本…"
  cd "${STRATEGY_DIR}"
  if (: > /dev/tty) 2>/dev/null; then
    exec ./install.sh "$@" < /dev/tty
  else
    exec ./install.sh "$@"
  fi
}

main "$@"
