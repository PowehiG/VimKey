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

[界面预览](#-界面预览) · [核心特性](#-核心特性) · [下载与支持机型](#-下载与支持的-mac-型号) · [Vim 语法覆盖](#-支持的-vim-语法与快捷键) · [架构与性能](#-架构与性能设计) · [English](#-english-overview)

</div>

---

当你连接外接显示器写代码时，闲置的 MacBook 原生屏幕可以变成一块优雅的 **Vim 实时语法仪表盘**：左侧呈现 70% 大尺寸 14.5u MacBook Pro 交互键盘，右侧实时解析当前已输入的 Vim 语法并高亮所有合法后继键。

例如按下 `6`，键盘与右侧面板立即联动提示 **`←↓↑→`**、**`hjkl`**、**`6dd`（删 6 行）**、**`6dw`（删 6 词）**、**`6x`（删 6 字）**、**`6G`（跳至第 6 行）**；切换到浏览器或聊天软件时，它会自动缩回 MacBook 顶部的 **灵动刘海**，切回终端或编辑器再丝滑下放展开。

---

## 界面预览

### 深色模式 · 输入计数 `6` 实时联动（监听 Ghostty）
![VimKey Dark Mode Preview](docs/images/preview-dark.png)

### 浅色模式 · 输入 `6d` 组合删除语法（监听 VS Code）
![VimKey Light Mode Preview](docs/images/preview-light.png)

### 灵动刘海收起态 · 精准贴合 MacBook 物理刘海左右翼
<div align="center">
  <img src="docs/images/notch-island.png" alt="VimKey Notch Island" width="460" />
</div>

---

## 核心特性

- **外接拓展屏自动感应**：通过 `CGDisplayIsBuiltin` 实时监听屏幕拓扑。连接外接显示器时自动在 Mac 原生屏显示（`.nonactivatingPanel` 绝不抢占外接屏编辑器焦点）；断开外接屏后静默驻留菜单栏，随时可一键开启「单屏预览 / 练习模式」。
- **三种原生窗口形态 + 全局快捷键 `⌃⌥V`**：
  - **灵动刘海（Notch Island）**：精准读取 MacBook `safeAreaInsets` 与 `auxiliaryTopLeftArea/RightArea`，在物理摄像头刘海两侧呈现纯黑灵动胶囊。开启「仅在编辑器与终端中监听」后，切到 Safari / 微信 / Finder 等**自动缩回刘海屏**，切回编辑器/终端**自动下放展开**；右键胶囊还可一键将前台应用加入白名单。
  - **悬浮玻璃（Floating Glass）**：原生 `NSVisualEffectView` 毛玻璃可拖拽面板，支持开关「展开时置于窗口顶层」。
  - **沉浸全屏（Immersive）**：铺满 Mac 原生屏并自动避开刘海与菜单栏安全区。
- **70/30 交互键盘 + 双向悬停联动**：
  - 还原 14.5u MacBook Pro 配列（含倒 T 方向键、双层字符键帽与顶部 `esc` + 实时修饰键状态条）。
  - 悬停右侧任意提示卡片即可在左侧键盘点亮对应键帽，悬停左侧键帽也会同步高亮右侧对应语法行；点击任意键帽可直接模拟输入练习。
- **动态可组合 Vim 语法状态机**：
  - 完整建模 `[计数] → [操作符] → [范围 / 文本对象]`，所有提示均根据实际输入的数字或操作符动态插值。
  - 支持常见 **`jk` / `jj` 快速退出插入模式** 映射识别（350ms 和弦窗口，可在设置开关），大幅减少模式不同步问题。
- **多编辑器通用 & 零卡顿轻量性能**：
  - 支持 Terminal、iTerm2、Ghostty、WezTerm、Kitty、Warp、VS Code、Cursor、Windsurf、Zed、JetBrains IdeaVim、Xcode、Neovide、Obsidian 等，内置硬件 `keyCode` 兜底（中文输入法下也能稳定联动），支持自定义白名单管理与 macOS 原生「登录时自动启动」。

---

## 下载与支持的 Mac 型号

### 直接下载安装包（推荐）

前往 [**GitHub Releases**](https://github.com/PowehiG/VimKey/releases/latest) 下载 **Universal Binary（`arm64` + `x86_64` 双架构通用）** 安装包：

- **DMG 镜像**：下载 `VimKey-v*-macOS-universal.dmg`，打开后将 `VimKey.app` 拖入 `Applications` 即可。
- **ZIP 压缩包**：下载 `VimKey-v*-macOS-universal.zip`，解压后将 `VimKey.app` 移至 `/Applications`。

### 支持的 Mac 型号与系统对照

要求 **macOS 14.0 (Sonoma) 及以上**（兼容 macOS 14 Sonoma / macOS 15 Sequoia / macOS 26 Tahoe），原生支持 Apple Silicon 与 Intel 芯片：

| 机型类别 | 支持的具体型号 | 适配体验 |
| :--- | :--- | :--- |
| **Apple Silicon 刘海屏 MacBook（最佳体验）** | MacBook Pro 14" / 16"（M1 / M2 / M3 / M4 系列）<br>MacBook Air 13" / 15"（M2 / M3 / M4 系列） | **完整体验**：外接屏自动在原生屏弹出 + 精准适配物理刘海的「灵动刘海」自动缩回/下放 |
| **非刘海屏 MacBook** | MacBook Air M1（2020）、MacBook Pro 13"（M1 / M2）<br>Intel MacBook Pro（2018+）、Intel MacBook Air（2020） | **完整支持**：外接屏自动在内置屏显示；无物理刘海时收起为屏幕顶部居中悬浮胶囊 |
| **桌面型 Mac** | Mac mini / Mac Studio / iMac / Mac Pro（Apple Silicon 及支持 macOS 14+ 的 Intel 机型） | **支持运行**：通过顶部菜单栏一键开启「单屏预览 / 练习模式」，支持悬浮玻璃、沉浸全屏与顶部胶囊 |

<details>
<summary><b>首次打开提示“无法验证开发者 / 文件已损坏”怎么办？</b>（点击展开）</summary>

由于本项目为免费开源应用、采用本地 ad-hoc 签名（未经过 Apple Developer 公证），首次从浏览器下载打开时 macOS Gatekeeper 会拦截隔离属性。在终端执行一次以下命令即可正常使用：

```bash
xattr -cr /Applications/VimKey.app
open /Applications/VimKey.app
```

</details>

<details>
<summary><b>如何开启全局按键监听（辅助功能权限）？</b>（点击展开）</summary>

1. 打开 VimKey 后点击顶部 **「打开辅助功能设置」**（或菜单栏入口），在 **系统设置 → 隐私与安全性 → 辅助功能** 中勾选 **VimKey**。
2. 约 1.5 秒内会自动生效（也可点击「重新检测」立即生效）；未授权时可开启顶部 **「本地练习」** 或直接点击键盘体验全部功能。
3. 若你是开发者并重新编译覆盖了 `.app`，因 ad-hoc 签名哈希变化，请在辅助功能列表中选中旧项点 **`-` 移除** 再点 **`+` 重新添加**；或使用固定本地证书签名：
   ```bash
   VIMKEY_SIGN_IDENTITY="Your Local Cert Name" ./scripts/build_app.sh --universal
   ```

</details>

---

## 支持的 Vim 语法与快捷键

| 类别 | 覆盖语法与功能 | 动态提示示例 |
| :--- | :--- | :--- |
| **计数与组合** | `1–9` 多位计数前置/中置叠加 | `6` → `6↓`、`6w`、`6dd`、`6dw`、`6x`、`6G` |
| **核心操作符** | `d`、`c`、`y`、`>`、`<`、`=`、`gu`、`gU`、`g~` | `6d` → `6dd`、`6dw`、`6d$`、`6di"`、`6d↓` |
| **文本对象** | `i`（内部）/ `a`（含边界）+ `w W s p " ' \` () [] {} <> t` | `di"`、`ci(`、`yi{`、`dap`、`cit` |
| **扩展前缀** | `g`（`gg`/`gd`/`ge`/`gj`/`gv`/`gi`）、`z`（`zz`/`zt`/`zb`/`za`）、`[`/`]`（函数/Diff/诊断）、`"`（寄存器 `"+`/`"_`/`"0`）、`m`/`'`/`` ` ``、`r`、`q`/`@` | `"+yy` 复制到系统剪贴板、`"\_dd` 无痕删除 |
| **窗口管理** | `⌃W` + `h/j/k/l` / `←↓↑→` / `v` / `s` / `q` / `o` / `=` / `w` | `⌃W v` 垂直分屏、`⌃W o` 独占当前窗口 |
| **Control 快捷键层** | Normal 下按住 `⌃ Control` 实时浮现 | `⌃D`/`⌃U` 半页、`⌃F`/`⌃B` 整页、`⌃R` 重做、`⌃O`/`⌃I` 历史、`⌃V` 块选 |
| **全模式支持** | `NORMAL`、`INSERT`（含 `jk`/`jj` 快捷退出）、`VISUAL` / `V-LINE` / `V-BLOCK`、`COMMAND (:)`、`SEARCH (/ ?)`、`REPLACE (R)` | 命令行 `:wq` / `:%s/` 实时过滤提示 |
| **应用全局快捷键** | **`⌃⌥V`**（Control + Option + V） | 任意应用中一键在「灵动刘海」收起与展开间切换 |

---

## 架构与性能设计

```mermaid
flowchart LR
    A["DisplayMonitor<br/>CGDisplayIsBuiltin & Notch Metrics"] --> D["AppController<br/>状态协调 / 编辑器白名单 / 自动刘海停靠"]
    B["GlobalKeyMonitor<br/>CGEventTap (.defaultTap) + keyCode 兜底"] --> D
    D --> C["VimKeyCore (纯 Swift)<br/>VimGrammarEngine 语法状态机"]
    C -->|"仅状态变化时刷新"| E["HintInspectorView<br/>右侧动态公式 & 提示卡片"]
    D -->|"高频交互隔离"| F["KeyboardInteractionState<br/>按键闪烁 & 双向悬停"]
    F -->|"Equatable 局部重绘"| G["KeyboardDeckView<br/>65 键 14.5u MacBook 键盘"]
    D --> H["WindowManager<br/>非抢占 NSPanel & 刘海丝滑形变"]
```

- **高频交互状态隔离**：将瞬时按键下压闪烁与鼠标悬停状态拆分到独立的 `KeyboardInteractionState`，配合 `EquatableKeycapCell`，单次按键或悬停仅局部重绘 1–2 个键帽，不触发顶栏与右侧面板重算。
- **Insert 模式零分配快路径**：在插入模式高速打字时，`VimGrammarEngine.process()` 直接返回 `false`，完全跳过 `GrammarSnapshot` 重建、右侧面板刷新与菜单栏重绘。
- **资源按需休眠与缓存**：窗口隐藏或收起在刘海屏时自动跳过键帽动画；`MenuBarController` 缓存 SF Symbol 图标并对状态做差量更新，零重复分配。

---

## 从源码构建

需要 macOS 14.0+ 与 Xcode Command Line Tools（`xcode-select --install`）：

```bash
git clone https://github.com/PowehiG/VimKey.git
cd VimKey

# 1. 运行 VimKeyCore 单元测试（10 项全覆盖）
./scripts/run_tests.sh

# 2. 编译本地原生架构应用 dist/VimKey.app（加 --universal 可打 arm64 + x86_64 通用包）
./scripts/build_app.sh

# 3. 一键产出 Universal 版 .dmg、.zip 与 SHA256SUMS.txt
./scripts/package_release.sh 1.0.0

# 4. 启动应用（单屏可追加 --preview 参数立即体验）
open dist/VimKey.app
```

---

## English Overview

**VimKey** is a native macOS (`SwiftUI` + `AppKit`) Vim grammar companion built for multi-monitor MacBook workflows:

- **Auto Built-In Display Companion**: Detects external displays via `CGDisplayIsBuiltin` and appears automatically on your Mac's built-in screen using a non-activating panel (never steals editor focus).
- **MacBook Notch Dynamic Island**: Reads exact physical notch metrics (`safeAreaInsets` & `auxiliaryTopLeftArea/RightArea`). When *Editor & Terminal Only* mode is enabled, switching to non-editor apps automatically retracts VimKey into the notch; switching back to your editor/terminal smoothly unfolds it. Press **`⌃⌥V`** anytime to toggle.
- **Composable Live Vim Grammar**: Tracks `[count] [operator] [motion / text-object]`, registers (`"`), `g`/`z`/`[`/`]`/`⌃W` prefixes, live `⌃ Control` shortcut overlay, and optional `jk`/`jj` Insert-mode escape chords.
- **Universal Binary (`arm64` + `x86_64`)**: Download `.dmg` or `.zip` from [GitHub Releases](https://github.com/PowehiG/VimKey/releases/latest) (macOS 14.0+). If Gatekeeper blocks first launch on unsigned builds, run `xattr -cr /Applications/VimKey.app`.

---

## Roadmap & Contributing

- [ ] 自定义 `<Leader>` 快捷键映射导入（支持 JSON / TOML）
- [ ] 可选 Neovim RPC 实时模式与键位同步桥接
- [ ] ISO / JIS 等更多 MacBook 键盘物理配列支持

欢迎提交 Issue、建议或 Pull Request！本项目采用 [MIT License](LICENSE) 开源。
