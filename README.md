# 莱派家私订造 · iOS 工具

本仓库包含两款独立的原生 SwiftUI 应用，面向全屋定制现场量尺与报价。

## 应用

| 应用 | 显示名称 | Bundle ID | 最低系统 |
| --- | --- | --- | --- |
| `LaipaiCalculator` | 莱派计算器 | `com.laipai.calculator` | iOS 15.0 |
| `LaipaiRuler` | 莱派量尺仪 | `com.laipai.ruler` | iOS 15.0 |

### 莱派计算器
- 标准计算器：四则运算、百分号、正负号、退格、表达式与最近计算记录
- 定制算尺算价：㎡ ↔ 平方呎、mm/cm/m/in 换算，柜体面积报价清单与一键复制

### 莱派量尺仪
- 实景量尺：ARKit + SceneKit 定点测距，支持 cm / mm / m / 英寸 / 英尺
- 水平仪：CoreMotion 实时倾角与气泡水平指示（±0.5° 变绿）
- 量尺记录：UserDefaults 本地保存、复制全部、滑动删除

量尺仪需要相机权限，用途说明为：`用于调用摄像头进行全屋定制实景测距量尺`。

## 本地生成工程

需要 macOS、Xcode 与 [XcodeGen](https://github.com/yonaskolb/XcodeGen)：

```bash
brew install xcodegen
xcodegen generate --spec LaipaiCalculator/project.yml --project LaipaiCalculator
xcodegen generate --spec LaipaiRuler/project.yml --project LaipaiRuler
```

## GitHub Actions 打包

推送到 `main` 或手动运行 `Build unsigned IPAs` 工作流后，会在 `macos-latest` 上编译两款应用，并生成：

- `LaipaiCalculator-unsigned.ipa`
- `LaipaiRuler-unsigned.ipa`

产物会上传为 Actions Artifact，并附加到 GitHub Release `v1.0.0`。这些 IPA 未签名，需使用自有证书重新签名后才能安装到设备。
