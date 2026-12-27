# dashu-installer 开发约束

公共治理权威源：[需求授权与最小充分设计](../AshareDashuStrategy/docs/00-governance/change-control.md#requirement-authorization) · 全局状态：[project-status.md](../AshareDashuStrategy/plans/project-status.md) · 项目集全景：[system-panorama.md](../AshareDashuStrategy/docs/00-overview/system-panorama.md)。

- **职责边界**：统一托管 CLI（`v*`）、Web（`web-v*`）和独立备份工具（`backup-v*`）的公开安装器与发行包；正式包由 `AshareDashuStrategy/tools/formal_release.py` 或 `DashuWeb/scripts/build_backup_release.py` 发布。
- **安全与校验红线**：`install-web.sh`（生产升级）与 `install-backup.sh` 保持显式版本 + SHA-256 强校验语义，`install.sh` 通过显式版本号固定下载，均不回退 `/releases/latest`；严禁提交任何密钥、凭据或真实账单。
- **强弱模型分工**：中大型/跨模块变更遵循“强模型规划 → 用户确认 → 弱模型执行”；遇计划外分歧或阻塞立即停下交回强模型。
- **分支规范（C1）**：`main` 为稳定主干；使用语义化短分支（`feat/`、`fix/`、`ops/`、`docs/`），PR 合并后删除。
- **本地门禁**：对修改的 shell 脚本执行 `sh -n install.sh install-web.sh install-dev.sh install-backup.sh`。
- **上手文档同步**：改动脚本参数、默认路径、前置依赖或校验语义时，按 [两类上手文档变更同步门禁](../AshareDashuStrategy/docs/00-governance/change-control.md#onboarding-doc-sync) 同步更新 `README.md`。
- **105 主机访问红线**：未经用户明确指令，不得对 `192.168.10.105`（UAT/PRD）执行任何操作（含只读 SSH）。
