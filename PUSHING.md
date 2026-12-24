# 推送到远端仓库指南（git@github.com:1099438829/pawmi.git）

本仓库已在本机初始化并完成首次提交（含三端工程、PostgreSQL 存储层、文档与原型）。
因当前运行环境没有配置 GitHub 账户凭证（无 SSH 密钥、无访问令牌），无法从这里直接推送。
你在自己电脑上执行下面任意一种方式即可完成推送并创建 PR。

## 方式 A：SSH（推荐）

```bash
# 1) 进入本工程目录
cd 3D-pet-companion

# 2) 添加远端（若已存在可跳过）
git remote add origin git@github.com:1099438829/pawmi.git

# 3) 推送主分支
git push -u origin main
```

前提：本机已生成 SSH 密钥并把公钥加到 GitHub（`Settings → SSH and GPG keys`），可用 `ssh -T git@github.com` 验证。

## 方式 B：HTTPS（用 GitHub Token 代替密码）

```bash
git remote add origin https://github.com/1099438829/pawmi.git
git push -u origin main
# 提示输入时：用户名填 GitHub 用户名，密码粘贴 Personal Access Token（repo 权限）
```

## 方式 C：直接在 GitHub 网页上传

仓库页面 → `uploading an existing file` —— 不推荐，文件较多且丢历史。

## 创建 PR

推送后进入仓库页，GitHub 会提示 `main had recent pushes` → 点 **Compare & pull request**。
标题建议：`feat: Pawmi 帕米 3D 虚拟宠物陪伴 App — 三端 MVP 工程 + PostgreSQL 存储层 + 全量文档`
描述可直接粘贴根目录 `README.md`（含运行方式与验证记录）。

如需走「功能分支 + PR」流程：

```bash
git checkout -b feat/pawmi-mvp
git push -u origin feat/pawmi-mvp
# 然后在 GitHub 网页上开 PR（base: main <- feat/pawmi-mvp）
```

## 注意事项

- `backend-go/.env` 已加入 `.gitignore`，真实 `LLM_API_KEY` / `DATABASE_URL` 密码**不会**进仓库；
- 首次提交已排除源 PNG（`assets/pets/*.png`，本地保留；App 实际用 `flutter-app/assets/pets/*.jpg`）、原型模板源文件、`node_modules`、`dist`、Flutter 构建产物。`prototype/index.html`（1.9MB 单文件原型）为有意保留的演示稿；
- 若 GitHub 页面提示 LFS 或超过 100MB 文件：仓库里最大文件是 `prototype/index.html`（1.9MB），无超限风险。
