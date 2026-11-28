# 没有 Mac，把 App 装到 iPhone 6s

结论：**可以装**。用 GitHub Actions 云编译出 IPA + Windows 上 Sideloadly 签名安装。
不需要 Mac、不需要付费开发者账号；免费 Apple ID 即可，签名有效期 7 天。

> 账号安全：Apple ID 应用专用密码只在 Sideloadly 本机输入，**不要发给任何人或 AI**。

---

## 总流程

```
[1] GitHub 建空仓库 → [2] 上传本项目全部文件 → [3] Actions 触发编译 → 下载 IPA
→ [4] Windows 装 iTunes + Sideloadly → [5] 用免费 Apple ID 签名安装 → [6] 手机信任证书
```

---

## 第一步：建 GitHub 仓库并上传代码

1. 登录 https://github.com （手机浏览器也行）。
2. 点右上角 `+` → **New repository**。
3. Repository name 填 `colorcard-ios`；选 **Public**；**不要**勾选 "Add a README"。
4. 点 **Create repository**。
5. 建好后把本项目 `ColorCardCapture` 目录下的**全部内容**上传进去（包括隐藏的 `.github` 文件夹）：
   - 网页上传时 `.github` 隐藏目录容易漏。最稳的是把整个文件夹拖进上传框，
     或确认 `.github/workflows/build-ipa.yml` 一定在仓库里。
   - 传完检查仓库根目录应有：`project.yml`、`README.md`、`ColorCardCapture/`、`Docs/`、`.github/`。

> 如果这一步你能让我代劳：把仓库建好告诉我仓库名，我直接把代码推上去并触发编译。

---

## 第二步：云编译 IPA

1. 打开仓库 → **Actions** 标签 → 左侧选 **Build unsigned IPA** → 右侧点 **Run workflow** → 再点绿色 **Run workflow** 按钮。
2. 等 3–8 分钟跑完，点本次运行，页面底部 **Artifacts** 里下载 `ColorCardCapture-unsigned.zip`。
3. 解压得到 `ColorCardCapture-unsigned.ipa`。

> GitHub 免费额度够偶尔编译。若 Actions 没出现，检查 `.github/workflows/build-ipa.yml` 是否上传成功。

---

## 第三步：Windows 上签名安装

1. 电脑安装 iTunes（64 位）：https://www.apple.com/itunes/download/
2. 下载 Sideloadly（Windows 版）：https://sideloadly.io/
3. 生成 Apple ID 应用专用密码：
   - 打开 https://appleid.apple.com → 登录 →「登录与安全」→「应用专用密码」→ 生成
   - 格式类似 `abcd-efgh-ijkl-mnop`（**不是** Apple ID 主密码）
4. USB 线连接 iPhone，解锁手机，弹窗点「信任此电脑」。
5. 打开 Sideloadly：
   - Apple ID：你的邮箱
   - Password：刚才的应用专用密码
   - IPA：选 `ColorCardCapture-unsigned.ipa`
   - Device：选你的 iPhone
   - 点 **Start**
6. 等签名+安装完成。
7. 手机：设置 → 通用 → VPN 与设备管理 → 点你的 Apple ID → **信任**。
8. 回桌面打开「色卡自动拍摄」，允许相机、相册权限。

---

## 第四步：使用

1. 打开 App → 点「启动」。
2. 镜头对着放卡的桌面。
3. 放好色卡 → 点橙色「**手动拍一张**」→ 必拍（最稳）。
4. 或开「自动检测放卡拍摄」：放卡、松手、别动 → 自动拍；拿走卡自动解锁。
5. 照片在系统相册；OCR 文字点「导出CSV」用分享面板存出来。

---

## 7 天过期怎么办

免费 Apple ID 签名有效期 7 天，过期后 App 打不开。处理：

- **保持 Sideloadly 和 IPA 文件**，过期前用同一个 IPA 再点一次 **Start** 重签即可（照片/CSV 不丢，覆盖安装）；
- 或加入 Apple Developer Program（$99/年 ≈ ¥688）用正式签名，一年不用重签。

> 建议：把 IPA 存在固定位置（如 `E:\色卡iOS\`），手机日历设个 6 天后提醒重签。

---

## 失败排查

| 现象 | 处理 |
|---|---|
| Actions 没出现 / 编译失败 | 确认 `.github/workflows/build-ipa.yml` 已上传，重新 Run workflow |
| Sideloadly 报密码错 | 必须用「应用专用密码」，不是 Apple ID 主密码 |
| 安装后打不开 | 设置 → 通用 → VPN 与设备管理 → 信任证书 |
| App 黑屏 | 检查相机权限；关闭占用相机的其他 App |
| 识别不到色卡 | 光线要足、标签文字在画面内；或直接用「手动拍一张」 |
| 想取出 CSV | App 内点「导出CSV」→ 存到「文件」或发微信 |
