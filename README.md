# 色卡自动拍摄 · iOS 版（iPhone 6s 可用）

用 iPhone 直接完成「拍色卡 → 裁剪 → OCR 文字 → 存相册 + CSV」的 Swift 项目。
**不需要 iVCam、不需要云端 OCR、不需要 API key、不需要 Mac 本地编译。**

已适配 iPhone 6s / iOS 15.8.8。功能与安卓版对齐。

---

## 核心能力（已与安卓版对齐）

1. **手动拍一张（保底，最可靠）**：放好色卡点一下必拍，绕过自动检测。
   实测下来自动检测受桌面光照影响，手动按钮才是 100% 可靠的路径。
2. **自动检测放卡拍摄**：Apple Vision 识别色卡关键词（品名/成份/克重/门幅/色号…），
   连续 2 次命中且画面清晰才拍，拍完锁定，拿走色卡自动解锁，防连拍。
   可在界面开关。
3. **自动裁剪**：检测画面中的中性白卡纸矩形，裁掉桌面/手等背景；
   检测不到白卡时返回原图兜底（绝不返回空图）。
4. **OCR 文字**：Vision 四方向识别，中文准确率高，无需下载语言包。
5. **CSV 导出**：序号/时间/照片名/OCR文字，与安卓版同格式；
   点「导出CSV」用系统分享面板存到文件/微信/网盘。
6. **照片存系统相册**：独立相册「最近项目」可见，文件名形如 `色卡_1127_204102.jpg`。

---

## 用法（推荐流程）

1. 打开 App → 点「启动」，允许相机/相册权限。
2. 把镜头对着放卡的桌面（先别放卡）。
3. **放好色卡 → 点橙色的「手动拍一张」** → 必拍，界面显示「已拍第 N 张」。
4. 想自动化：打开「自动检测放卡拍摄」开关，放卡、松手、别动，会自动拍；
   拍完拿走卡，自动解锁下一张。
5. 照片去系统相册看；OCR 文字点「导出CSV」取出汇总。

> 提示：iPhone 6s 性能有限，自动检测每 5 帧分析一次，Vision 识别约 1–2 秒。
> 想最快最稳，用手动拍。

---

## 安装方式（没有 Mac 也能装）

完整步骤见 [Docs/无Mac编译安装.md](Docs/无Mac编译安装.md)：
云编译 IPA → Windows Sideloadly 用免费 Apple ID 签名安装 → 手机信任证书。

> 免费 Apple ID 签名有效期 7 天，到期需用同一个 IPA 重新签一次（详见文档）。
> 账号安全：Apple ID 应用专用密码只在 Sideloadly 本机输入，不要发给任何人或 AI。

---

## 文件结构

```text
ColorCardCapture/
├── project.yml                       # XcodeGen 配置
├── .github/workflows/build-ipa.yml   # 云编译脚本（GitHub Actions，无需签名）
├── README.md
└── ColorCardCapture/
    ├── ColorCardCaptureApp.swift     # 入口
    ├── ContentView.swift             # SwiftUI 界面：手动按钮/自动开关/导出
    ├── CameraController.swift        # 采集、双路径拍摄、落盘、CSV
    ├── CardCropper.swift             # 白卡区域检测与裁剪
    ├── VisionTextRecognizer.swift    # Vision 四方向 OCR + 关键词判定
    ├── ImageQuality.swift            # 清晰度/对比度质量门禁
    └── Info.plist                    # 相机/相册权限说明
```

## 可调参数位置

- 色卡关键词：`VisionTextRecognizer.cardKeywords`
- 背景排除词：`VisionTextRecognizer.backgroundKeywords`
- 自动触发稳定帧数：`CameraController.captureOutput()` 里的 `stableCount >= 2`
- 裁剪白卡阈值：`CardCropper` 的 `brightLow/brightHigh/neutralMaxDiff/minRatio`
- 质量阈值：`ImageQuality.evaluate()` 中的 `sharpness < 5`、`contrast < 18`

## 已知限制

- 免费签名 7 天过期，需重签；付费开发者账号（¥688/年）可避免。
- App 退到后台后相机会停止，需保持前台运行。
- Vision 对印刷体准确，手写编号可能误读，重要编号建议打印标签。
