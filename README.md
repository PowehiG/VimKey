<div align="center">

# VimKey

**macOS 原生副屏 & 灵动刘海 Vim 实时语法提示器**  
*A native Apple-aesthetic Vim grammar HUD & interactive MacBook keyboard companion for macOS.*

[![macOS](https://img.shields.io/badge/macOS-14.0%2B-000000?logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Arch](https://img.shields.io/badge/Arch-Apple%20Silicon%20%2B%20Intel-1D1D1F)](https://github.com/PowehiG/VimKey/releases/latest)
[![Release](https://img.shields.io/github/v/release/PowehiG/VimKey?color=0A84FF)](https://github.com/PowehiG/VimKey/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?logo=swift&logoColor=white)](https://www.swift.org/)
[![CI](https://github.com/PowehiG/VimKey/actions/workflows/ci.yml/badge.svg)](https://github.com/PowehiG/VimKey/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-30D158.svg)](LICENSE)

</div>

---

当你连接外接显示器写代码时，**VimKey** 会自动唤醒在 **Mac 原生屏幕**上：左侧呈现 14.5u MacBook Pro 交互键盘，右侧实时解析你当前已输入的 Vim 语法序列并高亮所有可关联的后继按键。例如按下 `6`，键盘与右侧面板会立即提示 `←↓↑→`、`hjkl`、`6dd`（删 6 行）、`6dw`（删 6 词）、`6x`（删 6 字）、`6G`（跳至第 6 行）等组合键；切到浏览器或聊天软件时，它还会自动缩回 MacBook 顶部的 **灵动刘海** 中，丝毫不遮挡底层窗口。

> When an external display is connected, **VimKey** automatically appears on your Mac's **built-in screen** without ever stealing editor focus—showing a sculpted MacBook keyboard on the left and a live, context-aware Vim grammar inspector on the right. Switch away from your editor/terminal, and it smoothly retracts into the **MacBook Notch Island**.

## 界面预览 / Preview

### 深色模式 · 输入计数 `6` 实时联动（Dark Mode）
![VimKey Dark Mode Preview](docs/images/preview-dark.png)

### 浅色模式 · 输入 `6d` 组合删除语法（Light Mode）
![VimKey Light Mode Preview](docs/images/preview-light.png)

### 灵动刘海收起态（MacBook Notch Dynamic Island）
<div align="center">
  <img src="docs/images/notch-island.png" alt="VimKey Notch Island" width="460" />
</div>

---

## 核心特性 / Features

- **外接拓展屏自动感应**：通过 `CGDisplayIsBuiltin` 实时监听屏幕拓扑。连接外接显示器时自动在 Mac 原生屏显示（`.nonactivatingPanel` 绝不抢占外接屏编辑器焦点）；单屏时静默驻留顶部菜单栏，并支持一键开启「单屏预览 / 练习模式」。
- **三种原生窗口形态一键切换**：
  - **灵动刘海（Notch Island）**：精准适配 MacBook 物理刘海左右翼。配合「仅在编辑器与终端中监听」使用时，切到 Safari / 微信 / Finder 等应用**自动缩回刘海屏**，切回编辑器或终端**自动下放展开**，不遮挡底层应用。
  - **悬浮玻璃（Floating Glass）**：可拖拽毛砂玻璃卡片，支持在设置中开关「展开时置于窗口顶层」。
  - **沉浸全屏（Immersive）**：铺满 Mac 原生屏并自动适配刘海与菜单栏安全区。
- **动态可组合 Vim 语法状态机（`VimKeyCore`）**：
  - 完整建模 `[计数] → [操作符] → [范围 / 文本对象]` 语法树，支持动态数字插值（输入 `6` 即实时生成 `6dd` / `6dw` / `6↓` / `6G`）。
  - 覆盖 `d` / `c` / `y` / `>` / `<` / `=` 操作符、`i`/`a` 文本对象（`di"`、`ci(`、`yi{` 等）、`g` / `z` / `[` / `]` / `"` 寄存器 / `⌃W` 分屏前缀、按住 `⌃ Control` 浮现的快捷键层，以及 Normal / Insert / Visual / Command / Search / Replace 全模式。
- **14.5u MacBook Pro 交互键盘**：
  - 还原真实 MacBook 配列（含倒 T 方向键与顶部 `esc` + 实时修饰键状态条）。
  - 按键实时弹簧下压反馈；合法后继按键按语义着色并标注中文微提示，无关键自动柔化降暗；悬停右侧提示卡片即可在键盘上同步点亮对应键帽，点击任意键帽可直接模拟输入体验。
- **多编辑器通用全局监听**：
  - 基于 macOS `CGEventTap`（原样透传事件，零延迟、不拦截按键）+ `NSEvent` 兜底，通用于 Terminal、iTerm2、Ghostty、WezTerm、Kitty、Warp、VS Code、Cursor、Windsurf、Zed、JetBrains IdeaVim、Xcode、Neovide 等，内置硬件 `keyCode` 兜底（中文输入法下也能稳定识别）。

---

## 快速开始 / Quick Start

### 方式一：直接下载安装包（推荐）/ Download Prebuilt App

前往 [GitHub Releases](https://github.com/PowehiG/VimKey/releases/latest) 下载 **Universal 通用安装包**（同时提供 `.dmg` 与 `.zip`）：

- **DMG 安装包**：打开 `VimKey-v*-macOS-universal.dmg`，将 `VimKey.app` 拖入 `Applications` 文件夹即可。
- **ZIP 压缩包**：解压 `VimKey-v*-macOS-universal.zip`，将 `VimKey.app` 移至 `/Applications` 目录。

> **首次打开提示（未公证开源应用）**：由于本项目为免费开源应用、使用本地自签名（未购买 Apple Developer 公证证书），首次从浏览器下载打开时 macOS 可能提示“无法验证开发者”或“已损坏”。在终端执行一次以下命令移除下载隔离属性即可正常启动：
> ```bash
> xattr -cr /Applications/VimKey.app
> open /Applications/VimKey.app
> ```

### 支持的 Mac 型号与系统 / Supported Mac Models

安装包采用 **Universal Binary（`arm64` + `x86_64`）**，要求 **macOS 14.0 (Sonoma) 及以上**：

| 机型分类 | 支持的具体型号 | 功能适配情况 |
| :--- | :--- | :--- |
| **Apple Silicon 刘海屏 MacBook（最佳体验）** | MacBook Pro 14" / 16"（M1 / M2 / M3 / M4 系列）<br>MacBook Air 13" / 15"（M2 / M3 / M4 系列） | **完整支持**：原生屏副屏自动弹出 + 物理刘海左右翼贴合「灵动刘海」自动缩回/下放 |
| **非刘海屏 MacBook** | MacBook Air M1（2020）、MacBook Pro 13"（M1 / M2）<br>Intel MacBook Pro（2018+）、Intel MacBook Air（2020） | **完整支持**：外接屏时自动弹出在内置屏；无物理刘海时自动以顶部「悬浮灵动胶囊」收起 |
| **桌面级 Mac** | Mac mini / Mac Studio / iMac / Mac Pro（Apple Silicon 及支持 macOS 14+ 的 Intel 机型） | **支持**：可通过菜单栏一键开启「单屏预览 / 练习模式」，支持悬浮玻璃、沉浸全屏与顶部胶囊收起 |

### 方式二：从源码构建 / Build from Source

需要 macOS 14.0+ 与 Xcode Command Line Tools (`xcode-select --install`)：

```bash
git clone https://github.com/PowehiG/VimKey.git
cd VimKey

# 1. 运行 Vim 语法引擎单元测试
./scripts/run_tests.sh

# 2. 编译并打包为原生 macOS 应用 dist/VimKey.app（加 --universal 可打通用双架构包）
./scripts/build_app.sh

# （可选）一键测试 + 构建 Universal 二进制并产出 .dmg / .zip / SHA256SUMS.txt
./scripts/package_release.sh 1.0.0

# 3. 正式启动（外接拓展屏时自动在 Mac 原生屏显示，单屏静默驻留菜单栏）
open dist/VimKey.app

# （可选）单屏环境下直接弹出预览 & 本地练习窗口
./dist/VimKey.app/Contents/MacOS/VimKey --preview
```

---

## 权限配置说明 / Accessibility Permission

1. 首次全局监听时，点击应用顶部的 **「打开辅助功能设置」**（或菜单栏入口），在 **系统设置 → 隐私与安全性 → 辅助功能** 中勾选 **VimKey**。
2. 授权后约 1.5 秒自动生效（也可点击「重新检测」立即生效）；未授权时仍可开启顶部 **「本地练习」** 或直接点击键盘体验全部语法提示。
3. **开发者重编译提示**：本地默认使用 ad-hoc 签名（`codesign --sign -`）。如果自己修改代码重新运行 `./scripts/build_app.sh`，macOS 会因二进制签名哈希变化而需要你在辅助功能列表中先选中旧项点 **`-` 移除** 再点 **`+` 重新添加**；你也可以通过环境变量指定固定的本地自签名证书来避免跨编译重授：
   ```bash
   VIMKEY_SIGN_IDENTITY="Your Local Cert Name" ./scripts/build_app.sh
   ```

---

## 项目结构 / Architecture

```text
VimKey/
├── Package.swift
├── Sources/
│   ├── VimKeyCore/               # 纯 Swift Vim 语法核心（零 AppKit 依赖，可独立单测）
│   │   ├── VimModels.swift       # 模式、键位枚举、语法槽位与快照模型
│   │   ├── VimGrammarEngine.swift# 可组合 Vim 语法状态机与动态上下文提示引擎
│   │   └── KeyboardLayout.swift  # 精确 14.5u MacBook Pro ANSI 键盘几何定义
│   └── VimKeyApp/                # macOS 原生 SwiftUI + AppKit 应用层
│       ├── VimKeyApp.swift       # 应用入口与生命周期管理
│       ├── System/
│       │   ├── DisplayMonitor.swift    # 外接屏与 Mac 原生屏拓扑监测
│       │   ├── GlobalKeyMonitor.swift  # 全局按键监听、权限检测与硬件 keyCode 兜底
│       │   ├── WindowManager.swift     # 非抢占浮窗、刘海物理坐标测算与丝滑形变动画
│       │   └── MenuBarController.swift # 顶部菜单栏状态图标与快捷菜单
│       ├── State/
│       │   └── AppController.swift     # 全局状态协调、编辑器识别与自动刘海停靠逻辑
│       └── UI/
│           ├── MainCompanionView.swift # 主界面、顶栏与 70/30 响应式分栏
│           ├── KeyboardView.swift      # 苹果风 MacBook 交互键盘视图
│           ├── HintInspectorView.swift # 右侧动态语法公式与分组提示卡片
│           ├── NotchIslandView.swift   # MacBook 灵动刘海收起态胶囊视图
│           ├── SettingsPopoverView.swift
│           ├── Theme.swift
│           └── VisualEffectView.swift
├── Tests/
│   └── VimKeyCoreTests/
│       └── VimGrammarEngineTests.swift # 语法引擎与键盘几何单元测试
└── scripts/
    ├── build_app.sh              # 静态编译、图标生成、.app 打包与签名脚本
    ├── generate_icon.swift       # 程序化生成 Apple 风格 AppIcon.icns
    └── run_tests.sh              # 零依赖快速单测脚本
```

---

## License

本项目基于 [MIT License](LICENSE) 开源。欢迎提 Issue 与 PR！
