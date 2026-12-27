# Dashu Installer

Dashu 项目集统一公开安装器与发行包托管仓库（macOS / Linux：Apple Silicon arm64、Intel x86_64、Linux x86_64 / arm64）。

## 快速导航（双栏入口）

| 终端用户（免 GitHub 账号） | 开发者 / 协作者（4 仓源码） |
|---|---|
| [CLI 一键安装 (`install.sh`)](#cli-install) | [开发者一键安装 (`install-dev.sh`)](#dev-install) |
| [Web 安装与升级 (`install-web.sh`)](#web-install) | [安装参数与前置依赖](#prerequisites) |
| [独立备份工具 (`install-backup.sh`)](#backup-install) | [常见安装报错排查](#troubleshooting) |

## 发行产物对照表

| 产物 | 标签前缀 | 安装脚本 | 适用对象 |
|---|---|---|---|
| Dashu CLI 运行时包 | `v*` | `install.sh` | 终端用户、本地回测/实盘日扫及 Web 运行时依赖 |
| DashuWeb 应用包 | `web-v*` | `install-web.sh` | UAT / PRD Web 服务与 Huey 后台任务（从 `web-release.json` 读取配套 CLI 版本） |
| 独立备份工具 | `backup-v*` | `install-backup.sh` | 定时本地加密备份与双云投递 |

---

<a id="cli-install"></a>

## 一、终端用户 CLI 安装 (`install.sh`)

适用于运行策略回测与日常实盘日扫的终端用户，**无需 GitHub 账号或私有仓库权限**。

```sh
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install.sh | sh
```

常用参数（通过 `sh -s --` 传递）：

| 参数 | 说明 |
|---|---|
| `--dir <path>` | 安装目标目录（默认 `~/AshareDashu`） |
| `--version <vX.Y.Z>` | 显式指定 CLI 发行包版本（与 `--bundle` 互斥；脚本内默认兜底值可能滞后，建议显式指定最新正式版） |
| `--bundle <file>` | 使用本地发行包 `dashu-vX.Y.Z.tar.gz` 离线安装（与 `--version` 互斥） |
| `--archive <file>` | 传入本地 `raw.zip` 行情归档，跳过在线下载 |
| `--data-root <path>` | 透传至部署脚本：自定义数据根目录 |
| `--token-file <path>` | 透传至部署脚本：指定 Tushare token 文件 |
| `--force-config` | 透传至部署脚本：强制覆盖已有 `dashu-run.local.yaml` |
| `--skip-data` / `--skip-verify` | 透传至部署脚本：跳过自动数据初始化 / 可用性验证 |
| `--dry-run` / `--non-interactive` | 透传至部署脚本：仅预览计划 / 非交互执行 |

部署流程：下载公开 CLI 发行包 → 通过 `uv` 同步生产依赖 → 自动恢复 Raw 归档并构建 Cache 数据库 → 自动运行震荡期基准回测与空仓实盘扫描核验。

---

<a id="dev-install"></a>

## 二、开发者模式安装 (`install-dev.sh`)

适用于拥有私有仓库协作者权限（Collaborator）的开发者。脚本自动检测或补齐 `gh`（固定版本 `2.62.0`，安装至 `~/.local/bin/gh`）、引导浏览器一次性授权（`gh auth login --web`）、克隆 4 个核心仓库并同步开发环境。

```sh
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-dev.sh | sh
```

常用参数：

- `--dir <path>`：目标父目录（**默认 `${PWD}`**，克隆至 `${PWD}/AshareDashuStrategy` 等，注意与 `install.sh` 默认 `~/AshareDashu` 不同）。
- `--non-interactive`：非交互执行；未登录或缺参数时直接报错退出。
- 其余未知参数透传至 `AshareDashuStrategy/deploy/deploy.py --mode dev`（如 `--data-root`、`--force-config`、`--skip-data`、`--skip-verify`、`--dry-run`）。

前置工具：macOS 需要 `unzip`（与 Xcode Command Line Tools），Linux 需要 `tar`，均需 `git` 与 `curl`。

---

<a id="web-install"></a>

## 三、Web 服务安装与升级 (`install-web.sh`)

`install-web.sh` 不使用 `/releases/latest`；它会读取 Web 包内 `web-release.json` 获取配套的 `cli_version`、`cli_asset` 与 `cli_sha256`（**无硬编码固定 CLI 默认版本**）。

### 常用在线与离线命令

```sh
# 显式指定版本安装（建议总是显式传 --version；以实际正式发布版为准）
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-web.sh | sh -s -- \
  --dir ~/AshareDashu-web --version "$WEB_VERSION"

# 使用本地已缓存资产离线安装/升级（注意本地脚本需用 sh ./install-web.sh）
sh ./install-web.sh --dir ~/AshareDashu-web \
  --bundle ~/dashu-release-cache/web/dashu-web-vX.Y.Z.tar.gz \
  --cli-bundle ~/dashu-release-cache/cli/dashu-vX.Y.Z.tar.gz \
  --skip-data
```

### 参数与环境变量

| 参数 / 环境变量 | 说明 |
|---|---|
| `--dir <path>` | Web 安装根目录（非空目录须包含 `.env`，否则报 `TARGET_INCOMPLETE`） |
| `--env <UAT\|PROD>` | 指定环境类型；未传时读取 `DASHU_ENV_NAME`（默认 `UAT`） |
| `--version <web-vX.Y.Z>` | 显式指定 Web 发行包版本 |
| `--web-sha256 <hex>` | Web 发行包 SHA-256 校验值（`PROD` 必传） |
| `--cli-version <vX.Y.Z>` | 可选覆盖配套 CLI 版本 |
| `--bundle <file>` / `--cli-bundle <file>` | 指定本地 Web / CLI 发行包路径 |
| `--backup-config <abs-path>` | 已有 `PROD` 根升级必传：控制停服、加密备份、交接与复服 |
| `--skip-data` | 日常升级常用：保留现有 Web 数据与 Raw/Cache |
| `--skip-raw-update` / `--raw-tag <tag>` | 控制 Raw 更新行为与目标归档标签 |
| `--archive <file>` | 使用本地 `raw.zip` 离线导入 |
| `--non-interactive` | 非交互兼容参数 |

### 常见场景（与安全红线）

- **日常升级（保留 Web 数据与 Raw/Cache）**：传 `--skip-data`。
- **首次安装**：按环境准备 `.env`（首次 `PROD` 须设置 `DASHU_INGRESS_MODE=public` 或 `lan`，否则报 `INGRESS_MODE_REQUIRED`）。安装后访问 `http://<host>:8080`，首次无超级管理员时自动生成随机强密码并打印在安装日志中。
- **高危数据重置 / 生产 rebuild**：**禁止直接 `rm -rf data/*` 后重跑本脚本**（会被 `TARGET_INCOMPLETE` / `EXISTING_PROD` 护栏拒绝，且绕过备份窗口）。请遵循 `DashuWeb/docs/deployment.md` 与 `DashuWeb/docs/runbooks/production-rebuild.md` 执行。

### 生产环境 (`PROD`) 交接校验示例

```sh
git -C "$INSTALLER_REPO" show "$INSTALLER_SHA:install-web.sh" > "$HANDOFF/install-web.sh"
printf '%s  %s\n' "$INSTALLER_SCRIPT_SHA256" "$HANDOFF/install-web.sh" | shasum -a 256 -c -
printf '%s  %s\n' "$WEB_SHA256" "$WEB_BUNDLE" | shasum -a 256 -c -
printf '%s  %s\n' "$CLI_SHA256" "$CLI_BUNDLE" | shasum -a 256 -c -
sh "$HANDOFF/install-web.sh" --dir "$SITE_ROOT" --env PROD --skip-data \
  --version "$WEB_VERSION" --web-sha256 "$WEB_SHA256" \
  --bundle "$WEB_BUNDLE" --cli-bundle "$CLI_BUNDLE" --backup-config "$BACKUP_CONFIG"
```

---

<a id="backup-install"></a>

## 四、独立备份工具安装 (`install-backup.sh`)

从显式 `backup-vX.Y.Z` Release 安装（不接受预发布后缀；默认目录 **`/opt/dashu-backup`**）：

```sh
curl -fsSL "https://github.com/Dashu-Strategy/dashu-installer/releases/download/$BACKUP_VERSION/install-backup.sh" | sh -s -- --version "$BACKUP_VERSION"
```

- **强前置依赖**：**Python 3.12（精确匹配）**、`age` 命令行工具、宿主机 Python `PyYAML`（`import yaml`）。
- **常用参数**：`--dir <path>`（默认 `/opt/dashu-backup`）、`--bundle <file>` + `--sha256-file <file>`（成对离线安装）、`--rollback <backup-vX.Y.Z>`（目标版本须已存在于 `<dir>/releases/`，会执行导入健康检查并原子切换 `current` 软链）。
- **首次初始化**：创建 `config/` 与 `credentials/`（权限 `0700`）并生成默认 `enabled: false` 的 `config/prd.yml`（权限 `0600`）。

---

<a id="prerequisites"></a>

## 五、宿主机前置依赖总表

| 脚本 | 必选依赖 | 补充说明 |
|---|---|---|
| `install.sh` | `curl`、`tar` | 自动安装 `uv`；免 GitHub 账号 |
| `install-dev.sh` | `git`、`curl`、macOS `unzip` / Linux `tar` | 自动补齐 `gh` 至 `~/.local/bin/gh` |
| `install-web.sh` | `python3`、`tar`、`docker`、`docker compose`（在线下载另需 `curl`） | 已有 `PROD` 升级另需 `age` + `PyYAML`；首次 `PROD` 需 `DASHU_INGRESS_MODE` |
| `install-backup.sh` | **Python 3.12**、`age`、`PyYAML` | 目标 `--dir` 须由运行账户可写 |

---

<a id="troubleshooting"></a>

## 六、常见安装报错排查

| 错误码 / 提示 | 原因与处理 |
|---|---|
| `XCODE_CLT_MISSING` | macOS 缺少命令行工具，执行 `xcode-select --install` 后重试 |
| `CURL_MISSING` | 系统缺少 `curl`，使用包管理器安装或改用离线 `--bundle` |
| `ARG_CONFLICT` | 同时传入了 `--bundle` 与 `--version`，两者互斥，请只保留一个 |
| `TARGET_INCOMPLETE` | `install-web.sh` 指定的非空 `--dir` 缺少 `.env`，请确认目录路径或勿删 `.env` |
| `INGRESS_MODE_REQUIRED` | 首次 `PROD` 安装未在 `.env` 配置 `DASHU_INGRESS_MODE=public` 或 `lan` |
| `UPGRADE_RUNTIME_MISSING` | 已有 `PROD` 升级缺少 `age` 或宿主机 Python `PyYAML` |
| `Python 3.12 and age required` | `install-backup.sh` 未检测到精确 Python 3.12 或 `age` |
| `REPO_ACCESS_DENIED` | 开发者账号尚未被添加为私有仓库 Collaborator，请联系 Owner 授权 |
| `WEB_SHA_MISMATCH` / `CLI_SHA_MISMATCH` | 下载资产 SHA-256 与预期不符，请核对版本与摘要并重新下载 |
