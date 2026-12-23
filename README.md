# Dashu Installer

Dashu 项目集一键自举安装器（macOS / Linux）。

## 发行产物对照表

| 产物 | 标签前缀 | 安装脚本 | 适用对象 |
|---|---|---|---|
| Dashu CLI 运行时包 | `v*` | `install.sh` | 终端用户、本地回测/实盘日扫及 Web 运行时依赖 |
| DashuWeb 应用包 | `web-v*` | `install-web.sh` | UAT / PRD Web 服务与 Huey 后台任务（绑定指定 CLI 版本） |
| PRD 独立备份工具 | `backup-v*` | `install-backup.sh` | 105 宿主定时本地加密备份与双云投递 |

提供两种安装部署通道：
1. **终端用户一键安装**（面向普通用户）：零 GitHub 账号门槛、免 Token、公开免密下载预构建生产包并完成端到端数据与策略可用性核验；
2. **开发者模式安装**（面向项目开发者）：自动检测或补齐 GitHub CLI (`gh`)，引导个人账号浏览器授权，克隆 4 个私有仓库并配置完整开发环境。

---

## 一、终端用户快速开始（推荐）

适用于只想运行策略回测、日常实盘日扫的终端用户。**无需任何 GitHub 账号或私有仓库权限**。

在终端中直接运行：

```bash
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install.sh | sh
```

### 常用选项

可以通过 `-s --` 传递参数：

```bash
# 指定安装目标父目录（默认 ~/AshareDashu）
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install.sh | sh -s -- --dir ~/MyDashu

# 指定安装特定发行包版本（默认下载 v0.2.13）
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install.sh | sh -s -- --version v0.2.13

# 从本地发行包安装（离线部署或发布前预检，跳过网络下载发行包）
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install.sh | sh -s -- --bundle /path/to/dashu-latest.tar.gz

# 本地若已有 raw.zip 行情归档，直接旁路导入跳过 1.8GB 网络下载
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install.sh | sh -s -- --archive /path/to/raw.zip
```

### 终端用户部署流程
1. **免密下载**：自动从公开 Release 下载 ~1.4MB 生产发布包解压至目标目录；
2. **生产依赖同步**：通过 `uv` 锁定安装轻量生产依赖（自动排除 `tests/` 与开发测试包）；
3. **数据自动就绪**：自动从公开 Release 恢复 1.8GB Raw 归档行情（支持断点续传与网络重试）并构建 Cache 数据库；
4. **端到端可用性验证**：
   - 自动运行 125 交易日半年期震荡回测（收益率 +9.38%，最大回撤 -10.88%）；
   - 自动运行空仓实盘日扫可用性核验（生成买入意图建议与 HTML 报告）；
   - 打印清晰的四项就绪卡片与实盘账户配置操作指引。

---

## 二、开发者模式（开发与协同）

适用于参与 Dashu 策略或工具链核心开发的协作者。

### 权限前置准备
本项目核心仓库为私有仓库：
- 开发者**不需要也不应向任何人索取 Token/PAT**；
- 请联系项目 Owner（`Dashu-Strategy`）将你的个人 GitHub 账号添加为协作者（Collaborator）；
- 获得授权后，直接使用你自己的 GitHub 账号即可完成全流程部署。

### 开发者安装命令
```bash
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-dev.sh | sh
```

### 开发者部署流程
1. **环境预检**：检查系统架构、`git`、`curl` 及 macOS Xcode Command Line Tools；
2. **自动补齐 GitHub CLI (`gh`)**：若当前环境缺失 `gh`，自动从官方 Release 下载解压安装至 `~/.local/bin/gh`；
3. **个人账号认证**：检测 `gh auth status`。未登录时引导通过浏览器完成一次性设备码授权（`gh auth login --web`），自动绑定 Git 凭据集成；
4. **拉取 4 仓源码**：自动克隆 `AshareDashuStrategy`、`BrokerAccount`、`TushareDataDownloader`、`AshareDashuCacheBuilder`；
5. **开发依赖同步与验证**：各工程 `uv sync` 同步包含测试与开发环境的全量依赖，生成本地配置并完成基准验证。

---

## 三、Web 独立安装

本节旧版命令用于非生产测试。生产请按下方正式包校验流程执行，禁止以清空数据方式升级。

Web 包独立于 CLI 包发布。`install-web.sh` 会读取 `web-release.json`，下载固定版本的 CLI 运行时，再解压 Web 代码；Web 包本身不复制四个运行时仓库。

```bash
curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-web.sh | sh -s -- \
  --dir ~/AshareDashu-web --version web-v0.2.29
```

默认版本固定为 `web-v0.2.29`，不使用 `/releases/latest`。CLI 默认固定为 `v0.2.13`，避免备份工具发行改变下载目标。重复安装/回归使用本地缓存资产：

```bash
install-web.sh --dir ~/AshareDashu-web \
  --bundle ~/dashu-release-cache/web/dashu-web-v0.2.29.tar.gz \
  --cli-bundle ~/dashu-release-cache/cli/dashu-v0.2.13.tar.gz \
  --skip-data
```

安装后 Web 在 `http://<host>:8080` 提供服务。首次安装无活跃超级管理员时会自动生成唯一随机强密码管理员并打印在安装日志中（请登录后及时修改）；后续升级自动跳过，不会重置已有账号。

### 常见安装与升级场景

- **全新安装（在线拉取 Raw 并构建 Cache）**：
  ```bash
  curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --update-raw
  ```
- **全新安装（使用本地 `raw.zip` 离线导入）**：
  ```bash
  curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --archive /path/to/raw.zip
  ```
- **日常升级（保留 Web 数据 + 保留 Raw/Cache，最常用）**：
  ```bash
  curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --skip-data
  ```
- **升级并更新/重建 Raw/Cache（保留 Web 数据）**：
  ```bash
  # 如需彻底重做行情，先停服并执行：rm -rf ~/AshareDashu-web/AshareDashuStrategy/data/*
  curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --update-raw
  ```
- **升级并重置 Web 数据（保留 Raw/Cache）**：
  ```bash
  cd ~/AshareDashu-web
  docker compose -f DashuWeb/deploy/compose.release.yml down
  cp data/tushare.token /tmp/tushare.token.bak && rm -rf data/*
  mkdir -p data && mv /tmp/tushare.token.bak data/tushare.token && chmod 600 data/tushare.token
  curl -fsSL https://raw.githubusercontent.com/Dashu-Strategy/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --skip-data
  ```
- **Web 数据与 Raw/Cache 全部清空重建**：停服后执行 `rm -rf ~/AshareDashu-web/data/* ~/AshareDashu-web/AshareDashuStrategy/data/*`，再按「全新安装」命令执行，并重新注入 `data/tushare.token` 与 `configs/email.credential`。

### 生产环境 (`PROD`) 自动识别与安全护栏

先固定安装器的 Git 提交，取得正式回取输出的版本与 Web 摘要。首次安装指定 `--env PROD`。已有生产根按 `.env` 自动识别，拒绝降级。两种安装均须显式指定 `--version` 和 `--web-sha256`。已有生产根还须提供绝对路径 `--backup-config`，由升级控制器完成停服、加密备份、交接和复服。

## 支持平台

- macOS（Apple Silicon arm64 / Intel x86_64）
- Linux（x86_64 / arm64）

### PRD 备份工具安装

从指定 backup-vX.Y.Z Release 安装。目标目录须由运行账户可写。

```sh
curl -fsSL "https://github.com/Dashu-Strategy/dashu-installer/releases/download/$BACKUP_VERSION/install-backup.sh" | sh -s -- --version "$BACKUP_VERSION"
```

支持 `--dir`、`--bundle` 与 `--sha256-file` 成对离线安装，以及 `--rollback <版本>`。配置与凭据保留在安装根的 config 和 credentials 目录。

## PRD 正式包校验

生产安装使用已从 GitHub 回取并校验的版本化 Web 和 CLI 包。安装器要求显式指定 `--version` 和 `--web-sha256`。摘要来自独立回取验证结果。可用 `--bundle` 和 `--cli-bundle` 指定缓存文件。已有 PROD 还须提供绝对路径 `--backup-config`。

新格式要求 Web 和 CLI 清单的源码身份及版本绑定一致。旧包仅适用于非生产历史用途。默认版本保持不变，正式生产必须显式指定新版本。

## 生产发布交接

使用正式版本资产及其 SHA-256，固定安装器提交。按 DashuWeb 的 production-rebuild 手册准备环境和备份配置。已有 PROD 升级使用 install-web.sh 的 --env PROD、--skip-data、--version、--web-sha256、--bundle、--cli-bundle 和 --backup-config 参数。先确认备份锁与维护窗口。03:30 旧任务退役后保留独立备份定时器。实际密钥由受控渠道提供。

生产交接时先从已批准的完整提交回取安装器，核对其 SHA-256。以下变量均为待填的已验证值，候选包不得用于生产。

```sh
git -C "$INSTALLER_REPO" show "$INSTALLER_SHA:install-web.sh" > "$HANDOFF/install-web.sh"
printf '%s  %s\n' "$INSTALLER_SCRIPT_SHA256" "$HANDOFF/install-web.sh" | shasum -a 256 -c -
printf '%s  %s\n' "$WEB_SHA256" "$WEB_BUNDLE" | shasum -a 256 -c -
printf '%s  %s\n' "$CLI_SHA256" "$CLI_BUNDLE" | shasum -a 256 -c -
sh "$HANDOFF/install-web.sh" --dir "$SITE_ROOT" --env PROD --skip-data \
  --version "$WEB_VERSION" --web-sha256 "$WEB_SHA256" \
  --bundle "$WEB_BUNDLE" --cli-bundle "$CLI_BUNDLE" --backup-config "$BACKUP_CONFIG"
```

BACKUP_CONFIG 使用受控的绝对路径。安装前确认 Web 清单绑定的 CLI 摘要与 CLI_SHA256 一致。运行手册中的检查并取得生产操作授权后才执行安装命令。03:30 旧任务退役需单独核对，不自动改写 crontab。
