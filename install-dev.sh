#!/bin/sh
# Dashu 开发者一键自举部署入口（macOS / Linux）
# 适用于项目开发者：自动检测/补齐 GitHub CLI (gh)，引导浏览器授权，克隆主仓库并移交开发者部署 (install-dev.sh)。
set -eu

GH_STABLE_VERSION="2.62.0"
OWNER="Dashu-Strategy"
STRATEGY_REPO="AshareDashuStrategy"
GH_BIN=""

log() {
  printf '[installer-dev] %s\n' "$1" >&2
}

fail() {
  printf '错误 [%s]: %s\n' "$1" "$2" >&2
  exit 1
}

# 1. 检查基础环境与依赖
check_prerequisites() {
  OS="$(uname -s)"
  ARCH="$(uname -m)"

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

  command -v git >/dev/null 2>&1 || fail "GIT_MISSING" "未检测到 git 命令，请先安装 git 后重试。"
  command -v curl >/dev/null 2>&1 || fail "CURL_MISSING" "未检测到 curl 命令，请先安装 curl 后重试。"

  if [ "${OS}" = "Darwin" ]; then
    command -v unzip >/dev/null 2>&1 || fail "UNZIP_MISSING" "未检测到 unzip 命令。"
  else
    command -v tar >/dev/null 2>&1 || fail "TAR_MISSING" "未检测到 tar 命令。"
  fi
}

# 2. 查找已存在的 gh
find_gh() {
  if command -v gh >/dev/null 2>&1; then
    command -v gh
    return 0
  fi
  for p in "${HOME}/.local/bin/gh" /opt/homebrew/bin/gh /usr/local/bin/gh; do
    if [ -x "${p}" ]; then
      printf '%s\n' "${p}"
      return 0
    fi
  done
  return 1
}

# 3. 自动下载并安装 gh
ensure_gh() {
  EXISTING_GH="$(find_gh 2>/dev/null || true)"
  if [ -n "${EXISTING_GH}" ]; then
    GH_BIN="${EXISTING_GH}"
    return 0
  fi

  OS="$(uname -s)"
  ARCH="$(uname -m)"

  case "${OS}" in
    Darwin) OS_NAME="macOS" ;;
    Linux)  OS_NAME="linux" ;;
    *) fail "PLATFORM_UNSUPPORTED" "暂不支持的操作系统: ${OS}" ;;
  esac

  case "${ARCH}" in
    arm64|aarch64) ARCH_NAME="arm64" ;;
    x86_64|amd64)  ARCH_NAME="amd64" ;;
    *) fail "ARCH_UNSUPPORTED" "暂不支持的 CPU 架构: ${ARCH}" ;;
  esac

  DEST_DIR="${HOME}/.local/bin"
  DEST_GH="${DEST_DIR}/gh"
  mkdir -p "${DEST_DIR}"

  TMP_DIR="$(mktemp -d 2>/dev/null || mktemp -d -t 'dashu-gh')"
  trap 'rm -rf "${TMP_DIR}"' EXIT INT TERM

  if [ "${OS_NAME}" = "macOS" ]; then
    PKG_NAME="gh_${GH_STABLE_VERSION}_macOS_${ARCH_NAME}.zip"
    URL="https://github.com/cli/cli/releases/download/v${GH_STABLE_VERSION}/${PKG_NAME}"
    log "未检测到 gh，正在自动从 GitHub Releases 下载 ${PKG_NAME}…"
    curl -fsSL "${URL}" -o "${TMP_DIR}/${PKG_NAME}" || fail "DOWNLOAD_FAILED" "下载 gh 失败，请检查网络。"
    unzip -q -o "${TMP_DIR}/${PKG_NAME}" -d "${TMP_DIR}"
    EXTRACTED_BIN="$(find "${TMP_DIR}" -type f -name gh -perm +111 2>/dev/null || find "${TMP_DIR}" -type f -name gh)"
  else
    PKG_NAME="gh_${GH_STABLE_VERSION}_linux_${ARCH_NAME}.tar.gz"
    URL="https://github.com/cli/cli/releases/download/v${GH_STABLE_VERSION}/${PKG_NAME}"
    log "未检测到 gh，正在自动从 GitHub Releases 下载 ${PKG_NAME}…"
    curl -fsSL "${URL}" -o "${TMP_DIR}/${PKG_NAME}" || fail "DOWNLOAD_FAILED" "下载 gh 失败，请检查网络。"
    tar -xzf "${TMP_DIR}/${PKG_NAME}" -C "${TMP_DIR}"
    EXTRACTED_BIN="$(find "${TMP_DIR}" -type f -name gh -perm +111 2>/dev/null || find "${TMP_DIR}" -type f -name gh)"
  fi

  if [ -z "${EXTRACTED_BIN}" ] || [ ! -f "${EXTRACTED_BIN}" ]; then
    fail "EXTRACT_FAILED" "解压 gh 失败，未找到可执行文件。"
  fi

  cp "${EXTRACTED_BIN}" "${DEST_GH}"
  chmod 0755 "${DEST_GH}"
  rm -rf "${TMP_DIR}"
  trap - EXIT INT TERM

  log "gh 已成功自动安装至 ${DEST_GH}"
  GH_BIN="${DEST_GH}"
  return 0
}

# 4. 确保 GitHub 账号已登录并完成 Git 凭据集成
ensure_gh_authenticated() {
  NON_INTERACTIVE="$1"

  if [ -z "${GH_BIN}" ] || [ ! -x "${GH_BIN}" ]; then
    fail "GH_NOT_FOUND" "未找到可执行的 GitHub CLI (gh)。"
  fi

  if "${GH_BIN}" auth status --hostname github.com >/dev/null 2>&1; then
    USER_INFO="$("${GH_BIN}" auth status --hostname github.com 2>&1 | grep -E 'account|Logged in' | head -n 1 | sed 's/^[ \t]*//' || true)"
    log "GitHub 认证状态：有效（${USER_INFO:-github.com}）"
  else
    if [ "${NON_INTERACTIVE}" = "true" ]; then
      fail "AUTH_REQUIRED" "未检测到 GitHub 登录状态。请先在终端运行 'gh auth login' 登录你的 GitHub 账号后再试。"
    fi

    HAS_TTY=false
    if (: > /dev/tty) 2>/dev/null; then
      HAS_TTY=true
    fi

    if [ "${HAS_TTY}" != "true" ]; then
      fail "AUTH_REQUIRED" "未检测到 GitHub 登录状态（或当前环境无交互终端）。请先在终端运行 'gh auth login' 登录你的 GitHub 账号后再试。"
    fi

    printf '\n检测到尚未登录 GitHub 账号。\n' > /dev/tty
    printf '本项目所有仓库均为私有仓库，需要通过 GitHub CLI 登录你的 GitHub 账号获取访问授权。\n' > /dev/tty
    printf '是否现在进行 GitHub 登录认证？ [Y/n]: ' > /dev/tty
    read -r ANSWER < /dev/tty || ANSWER=""
    case "${ANSWER}" in
      [nN]|[nN][oO])
        fail "AUTH_REJECTED" "未登录 GitHub 账号，无法访问私有仓库。"
        ;;
      *)
        ;;
    esac

    log "正在启动 GitHub 网页授权登录（请在浏览器中完成确认）…"
    "${GH_BIN}" auth login --hostname github.com --git-protocol https --web < /dev/tty || fail "AUTH_FAILED" "GitHub 登录认证未完成，请重试。"
  fi

  # 配置 git 凭据助手
  "${GH_BIN}" auth setup-git --hostname github.com >/dev/null 2>&1 || true
}

# 5. 预检主仓库访问权限
verify_main_repo_access() {
  log "预检私有仓库访问权限（${OWNER}/${STRATEGY_REPO}）…"
  if ! "${GH_BIN}" api "repos/${OWNER}/${STRATEGY_REPO}" --silent >/dev/null 2>&1; then
    fail "REPO_ACCESS_DENIED" "当前登录的 GitHub 账号无权访问私有仓库 ${OWNER}/${STRATEGY_REPO}。请联系项目 Owner (${OWNER}) 将你的 GitHub 账号添加为协作者后再重试。"
  fi
  log "私有仓库访问权限验证通过。"
}

main() {
  check_prerequisites

  PROJECT_DIR="${PWD}"
  NON_INTERACTIVE="false"

  # 解析过滤参数，提取 --dir，其余保留在 $@ 中透传
  n=$#
  while [ $n -gt 0 ]; do
    arg="$1"
    shift
    n=$((n - 1))
    case "${arg}" in
      --dir)
        [ $n -gt 0 ] || fail "ARG_MISSING" "--dir 缺少目录路径参数"
        PROJECT_DIR="$1"
        shift
        n=$((n - 1))
        ;;
      --dir=*)
        PROJECT_DIR="${arg#*=}"
        ;;
      --non-interactive)
        NON_INTERACTIVE="true"
        set -- "$@" "${arg}"
        ;;
      *)
        set -- "$@" "${arg}"
        ;;
    esac
  done

  # 规范化项目目录
  mkdir -p "${PROJECT_DIR}"
  PROJECT_DIR="$(CDPATH= cd -- "${PROJECT_DIR}" && pwd)"

  # 获取/安装 gh
  ensure_gh
  GH_DIR="$(dirname "${GH_BIN}")"
  case ":${PATH}:" in
    *:"${GH_DIR}":*) ;;
    *) PATH="${GH_DIR}:${PATH}"; export PATH ;;
  esac

  ensure_gh_authenticated "${NON_INTERACTIVE}"
  verify_main_repo_access

  TARGET_REPO_DIR="${PROJECT_DIR}/${STRATEGY_REPO}"
  if [ -d "${TARGET_REPO_DIR}" ]; then
    if [ -d "${TARGET_REPO_DIR}/.git" ]; then
      log "${STRATEGY_REPO} 已存在于 ${TARGET_REPO_DIR}，保留现有仓库并跳过克隆。"
    else
      fail "TARGET_EXISTS" "${TARGET_REPO_DIR} 已存在但不是 git 仓库，请先处理后再试。"
    fi
  else
    log "克隆主仓库 ${OWNER}/${STRATEGY_REPO} -> ${TARGET_REPO_DIR}"
    "${GH_BIN}" repo clone "${OWNER}/${STRATEGY_REPO}" "${TARGET_REPO_DIR}" || fail "CLONE_FAILED" "克隆主仓库失败。"
  fi

  log "移交执行主仓库开发者安装脚本…"
  cd "${TARGET_REPO_DIR}"
  if (: > /dev/tty) 2>/dev/null; then
    exec ./install-dev.sh "$@" < /dev/tty
  else
    exec ./install-dev.sh "$@"
  fi
}

main "$@"
