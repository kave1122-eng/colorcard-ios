# iOS 版调试：现在从哪开始（2026-11-28 更新）

## 一句话现状

源码早就改好了，但**还差一个 IPA 文件**没编出来。
iOS 不像安卓能在本机直接编译——必须借云端的 Mac 编译。
你之前 GitHub 网页一直没登录成功，所以我改用了 **Codemagic**（免费、更省事），
并把两套编译配置都修好了、源码包也重打好了。

---

## 三个卡点（按这个顺序解决）

| # | 卡点 | 谁能做 | 现状 |
|---|------|--------|------|
| 1 | 编出 IPA（云编译） | 你登录一次账号，我脚本接管 | 配置已就绪，等你登录 |
| 2 | iPhone 被电脑识别 | 需装 Apple 驱动（写 C 盘系统目录） | 未装，等你确认 |
| 3 | 签名装到 iPhone | **必须你本人**（Apple ID 应用专用密码） | 安全红线，不代做 |

---

## 第 1 步：云编译出 IPA（推荐 Codemagic）

Codemagic 免费账户每月 500 分钟 macOS 编译额度，够用。支持用 **Google 账号**或 GitHub 账号登录。

### 1.1 先建一个 Git 仓库（放源码用）

Codemagic 必须从一个 Git 仓库读代码。三选一，哪个顺手用哪个：

- **GitHub**：github.com → 右上角 `+` → New repository → 名字填 `colorcard-ios` → 选 **Public** → **不要**勾 README → Create repository
- **GitLab**：gitlab.com → New project → Create blank project → 名字 `colorcard-ios` → 选 Public
- **Bitbucket**：bitbucket.org → Create repository → 名字 `colorcard-ios`

> 这一步只需要建**空仓库**，不用上传代码——代码我这边推。

### 1.2 登录 Codemagic 并连上仓库

1. 打开 https://codemagic.io → 右上角 **Log in** → 用 Google 或 GitHub 账号登录（或 Sign up 注册，免费）。
2. 进控制台 → **Add application** → 选刚才建仓库的平台（GitHub/GitLab/Bitbucket）→ 授权 → 选中 `colorcard-ios` 仓库。
3. Codemagic 会自动检测到仓库根目录的 `codemagic.yaml`（我已写好），选择 **Build with codemagic.yaml**。
4. 点 **Start new build** → 选 `ios-unsigned-ipa` 工作流 → 开始。
5. 等 5–10 分钟，完成后在 **Artifacts** 里下载 `ColorCardCapture-unsigned.ipa`。

> 我已把 `codemagic.yaml` 和 GitHub 的 `build-ipa.yml` 都修正过一个路径 bug
> （原来在子目录跑 xcodegen 会失败，现改为根目录），两条路都能一次编过。

### 备选：如果你更想用 GitHub Actions

仓库建好后告诉我，我用一键脚本推代码 + 触发 Actions + 下载 IPA（前提是 GitHub 网页登录成功）。
仓库 → Actions → 选 `Build unsigned IPA` → Run workflow → 下载 artifact。

---

## 第 2 步：让电脑认出 iPhone 6s（需你确认装驱动）

诊断结果：电脑 USB 口上有"设备描述符请求失败"的未知设备，但**没有任何 Apple 驱动**
（没有 iTunes、没有 Apple Mobile Device 服务）——这就是 iPhone 插上没反应的原因。

解决：装 iTunes（它自带 iPhone 驱动）。
- 官网 https://www.apple.com/itunes/download/ 下 64 位 Windows 版。
- ⚠️ 这一步会往 `C:\Windows\System32\drivers` 写系统驱动（Windows 机制，无法改到 E 盘），
  属于系统级组件，和"软件不装 C 盘"不是一回事。装之前我需要你明确点头。
- 装好后重插 iPhone，解锁手机，弹窗点 **信任此电脑**。

---

## 第 3 步：签名装到 iPhone（只能你本人）

1. 电脑装 **Sideloadly**：https://sideloadly.io/ （Windows 版）。
2. 生成 Apple ID **应用专用密码**（不是 Apple ID 主密码）：
   https://appleid.apple.com → 登录 → 登录与安全 → 应用专用密码 → 生成，格式 `abcd-efgh-ijkl-mnop`。
3. Sideloadly 里选第 1 步下载的 IPA → 填你的 Apple ID + 应用专用密码 → 点 Start 安装。
4. 手机上：设置 → 通用 → VPN与设备管理 → 点你的 Apple ID → 信任。

> 免费签名 7 天到期，到期后连着电脑用 Sideloadly 重签一次即可（App 数据会保留）。

> 🔴 应用专用密码只在你本机的 Sideloadly 里输入，**不要发给任何人或 AI**。

---

## 我这边已经做完的

- ✅ iOS 源码改造（对齐安卓 v5：手动拍照、白卡裁剪、Vision OCR、CSV、防连拍）
- ✅ Codemagic 配置 `codemagic.yaml`（新建，免费额度可用）
- ✅ 修正 GitHub `build-ipa.yml` 的路径 bug
- ✅ 重打源码包 `色卡iOS_云编译源码包.zip`（12 文件，CRC 校验通过，含隐藏 `.github/`）

## 需要你回来做的（按顺序）

1. 建一个空 Git 仓库（`colorcard-ios`，GitHub/GitLab/Bitbucket 任一）
2. 登录 Codemagic 连仓库 → 触发编译 → 下载 IPA
3. 点头让我装 iPhone 驱动（iTunes）
4. 自己用 Sideloadly + Apple ID 应用专用密码签名安装

第 1、2 步做完告诉我，仓库名发我，推代码和排错我继续接管。
