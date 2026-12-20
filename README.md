# Dashu Installer

Dashu 项目集一键自举安装器（macOS / Linux）。

提供两种安装部署通道：
1. **终端用户一键安装**（面向普通用户）：零 GitHub 账号门槛、免 Token、公开免密下载预构建生产包并完成端到端数据与策略可用性核验；
2. **开发者模式安装**（面向项目开发者）：自动检测或补齐 GitHub CLI (`gh`)，引导个人账号浏览器授权，克隆 4 个私有仓库并配置完整开发环境。

---

## 一、终端用户快速开始（推荐）

适用于只想运行策略回测、日常实盘日扫的终端用户。**无需任何 GitHub 账号或私有仓库权限**。

在终端中直接运行：

```bash
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh
```

### 常用选项

可以通过 `-s --` 传递参数：

```bash
# 指定安装目标父目录（默认 ~/AshareDashu）
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh -s -- --dir ~/MyDashu

# 指定安装特定发行包版本（默认下载 v0.2.13）
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh -s -- --version v0.2.13

# 从本地发行包安装（离线部署或发布前预检，跳过网络下载发行包）
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh -s -- --bundle /path/to/dashu-latest.tar.gz

# 本地若已有 raw.zip 行情归档，直接旁路导入跳过 1.8GB 网络下载
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install.sh | sh -s -- --archive /path/to/raw.zip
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
- 请联系项目 Owner（`dinner3000`）将你的个人 GitHub 账号添加为协作者（Collaborator）；
- 获得授权后，直接使用你自己的 GitHub 账号即可完成全流程部署。

### 开发者安装命令
```bash
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-dev.sh | sh
```

### 开发者部署流程
1. **环境预检**：检查系统架构、`git`、`curl` 及 macOS Xcode Command Line Tools；
2. **自动补齐 GitHub CLI (`gh`)**：若当前环境缺失 `gh`，自动从官方 Release 下载解压安装至 `~/.local/bin/gh`；
3. **个人账号认证**：检测 `gh auth status`。未登录时引导通过浏览器完成一次性设备码授权（`gh auth login --web`），自动绑定 Git 凭据集成；
4. **拉取 4 仓源码**：自动克隆 `AshareDashuStrategy`、`BrokerAccount`、`TushareDataDownloader`、`AshareDashuCacheBuilder`；
5. **开发依赖同步与验证**：各工程 `uv sync` 同步包含测试与开发环境的全量依赖，生成本地配置并完成基准验证。

---

## 三、Web 独立安装（测试/生产）

Web 包独立于 CLI 包发布。`install-web.sh` 会读取 `web-release.json`，下载固定版本的 CLI 运行时，再解压 Web 代码；Web 包本身不复制四个运行时仓库。

```bash
curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-web.sh | sh -s -- \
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
  curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --update-raw
  ```
- **全新安装（使用本地 `raw.zip` 离线导入）**：
  ```bash
  curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --archive /path/to/raw.zip
  ```
- **日常升级（保留 Web 数据 + 保留 Raw/Cache，最常用）**：
  ```bash
  curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --skip-data
  ```
- **升级并更新/重建 Raw/Cache（保留 Web 数据）**：
  ```bash
  # 如需彻底重做行情，先停服并执行：rm -rf ~/AshareDashu-web/AshareDashuStrategy/data/*
  curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --update-raw
  ```
- **升级并重置 Web 数据（保留 Raw/Cache）**：
  ```bash
  cd ~/AshareDashu-web
  docker compose -f DashuWeb/deploy/compose.release.yml down
  cp data/tushare.token /tmp/tushare.token.bak && rm -rf data/*
  mkdir -p data && mv /tmp/tushare.token.bak data/tushare.token && chmod 600 data/tushare.token
  curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --skip-data
  ```
- **Web 数据与 Raw/Cache 全部清空重建**：停服后执行 `rm -rf ~/AshareDashu-web/data/* ~/AshareDashu-web/AshareDashuStrategy/data/*`，再按「全新安装」命令执行，并重新注入 `data/tushare.token` 与 `configs/email.credential`。

### 生产环境 (`PROD`) 自动识别与安全护栏

- **首次生产安装**可显式传 `--env PROD`（自动写入 `DASHU_ENV_NAME=PROD` 与 `DJANGO_SECURE_COOKIES=1`）：
  ```bash
  curl -fsSL https://raw.githubusercontent.com/dinner3000/dashu-installer/main/install-web.sh | sh -s -- \
    --dir ~/AshareDashu-web --version web-v0.2.29 --env PROD --update-raw
  ```
- **已有生产环境升级**：只要 `.env` 中已设置 `DASHU_ENV_NAME=PROD`，日常升级（如 `--skip-data`）无需重复传 `--env PROD`，脚本会自动识别为 `PROD` 并保留 `DASHU_ENV_NAME=PROD`。
- 识别为 `PROD` 后，脚本自动执行：
  1. 阻断 `DJANGO_DEBUG=1` 与弱/默认 `DJANGO_SECRET_KEY`（长度 `< 32`）；
  2. 对非 `DJANGO_SECURE_COOKIES=1` 或非 `https://` 的 `DASHU_PUBLIC_BASE_URL` 输出告警；
  3. 检测到已有 `data/app.sqlite3` 时，升级前自动备份 `data/` 到 `<安装目录>/backups/pre-upgrade-<YYYYMMDD-HHMMSS>/`；
  4. 镜像构建完成后先平滑 `docker compose stop worker web` 再 `up -d`，降低 SQLite 写锁风险。

## 支持平台

- macOS（Apple Silicon arm64 / Intel x86_64）
- Linux（x86_64 / arm64）

### PRD 备份工具安装

从指定 backup-vX.Y.Z Release 安装。目标目录须由运行账户可写。

```sh
curl -fsSL "https://github.com/dinner3000/dashu-installer/releases/download/$BACKUP_VERSION/install-backup.sh" | sh -s -- --version "$BACKUP_VERSION"
```

支持 `--dir`、`--bundle` 与 `--sha256-file` 成对离线安装，以及 `--rollback <版本>`。配置与凭据保留在安装根的 config 和 credentials 目录。
