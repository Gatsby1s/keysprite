# KeySprite - macOS 自动化工具

> 现代化的 macOS 自动化工具。录制、回放和自动化你的重复性任务，使用原生 Swift 构建。

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![macOS](https://img.shields.io/badge/macOS-13.0+-blue.svg)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.9+-orange.svg)](https://swift.org)

[English](README.md) | 简体中文

## 为什么选择 KeySprite？

厌倦了 macOS 上的重复性任务？KeySprite 是一个开源自动化工具，让你可以：

- 🎬 **录制** 鼠标和键盘操作
- 🔄 **回放** 一键执行或使用快捷键
- 🖼️ **查找 UI 元素** 通过图像、OCR 或无障碍 API
- 🐛 **调试** 单步执行和可视化
- 🔒 **100% 本地** - 无云端、无追踪、无遥测

使用现代 Swift + SwiftUI 构建。MIT 开源协议。

## 功能特性

### 核心自动化
- 录制和回放鼠标点击、拖拽、键盘输入
- 支持多种选择策略：
  - **坐标定位**：绝对或相对坐标
  - **图像匹配**：基于模板的 UI 元素检测
  - **OCR 识别**：使用 Vision 框架进行文字识别
  - **无障碍 API**：原生 macOS UI 元素定位

### 脚本管理
- 可视化脚本编辑器，支持拖拽
- 变量、循环和条件逻辑
- 脚本库，支持标签和搜索
- 导入/导出脚本

### 调试与日志
- 单步执行
- 可视化高亮目标元素
- 详细的执行日志和截图
- 重试和恢复机制

### 高级功能
- 全局快捷键支持
- 定时执行
- 多显示器支持
- 可复用的 UI 元素模板库

## 安装

### 系统要求
- macOS 13.0 (Ventura) 或更高版本
- Xcode 15.0+（从源码构建）

### 从源码构建

```bash
git clone https://github.com/Gatsby1s/keysprite.git
cd keysprite
cd apps/KeySpriteMac
swift build
```

### 权限要求

KeySprite 需要以下 macOS 权限：
- **辅助功能**：发送输入和读取 UI 元素
- **输入监控**：录制键盘和鼠标事件
- **屏幕录制**：用于图像匹配和 OCR
- **自动化**：控制其他应用程序

首次启动时，应用会引导你授予这些权限。

## 快速开始

1. **启动 KeySprite**
2. **授予所需权限**（首次启动时）
3. **创建新脚本**
4. **点击"录制"** 并执行你的操作
5. **停止录制** 并保存脚本
6. **回放** 一键执行或分配快捷键

## 使用场景

- 自动化重复的网页表单填写
- Finder 中的批量文件操作
- 定时数据录入任务
- 浏览器自动化测试
- 桌面应用工作流
- 屏幕抓取和数据提取

## 架构

```
keysprite/
├── apps/KeySpriteMac/       # 主 macOS 应用
│   ├── Sources/             # Swift 源代码
│   └── Tests/               # 单元测试
├── core/                    # 共享自动化引擎
├── docs/                    # 文档
│   ├── PRD.md              # 产品需求文档
│   └── DEVELOPMENT_PLAN.md # 开发路线图
└── scripts/                 # 构建和工具脚本
```

## 技术栈

- **UI**：SwiftUI + AppKit
- **自动化**：Accessibility API、CGEvent、Apple Events
- **图像处理**：Vision 框架（OCR）、Core Image
- **屏幕捕获**：ScreenCaptureKit
- **存储**：SQLite（脚本和日志）

## 开发路线图

- [x] 基础录制和回放
- [x] 图像匹配和 OCR
- [x] 可视化步骤编辑器
- [x] 调试和日志
- [ ] 脚本市场（社区驱动）
- [ ] 插件系统（自定义动作）
- [ ] 云同步（可选，隐私优先）
- [ ] iOS 伴侣应用（远程触发）

## 贡献

欢迎贡献！请阅读 [CONTRIBUTING.md](CONTRIBUTING.md) 了解贡献指南。

### 开发环境设置

```bash
# 克隆仓库
git clone https://github.com/Gatsby1s/keysprite.git
cd keysprite

# 在 Xcode 中打开
open apps/KeySpriteMac/Package.swift

# 或从命令行构建
cd apps/KeySpriteMac
swift build
swift test
```

## 与其他工具对比

| 功能 | KeySprite | AutoHotkey | Hammerspoon | Keyboard Maestro |
|------|-----------|------------|-------------|------------------|
| 平台 | macOS | Windows | macOS | macOS |
| 开源 | ✅ | ✅ | ✅ | ❌ |
| 可视化编辑器 | ✅ | ❌ | ❌ | ✅ |
| 图像匹配 | ✅ | ✅ | ❌ | ✅ |
| OCR | ✅ | ❌ | ❌ | ✅ |
| 价格 | 免费 | 免费 | 免费 | $36 |

## 开源协议

MIT License - 详见 [LICENSE](LICENSE)

## 致谢

- 灵感来自 AutoHotkey 和 Keyboard Maestro
- 使用 Apple 原生框架构建
- 社区驱动开发

## 支持

- 🐛 [报告 Bug](https://github.com/Gatsby1s/keysprite/issues)
- 💡 [功能建议](https://github.com/Gatsby1s/keysprite/issues)
- 💬 [讨论区](https://github.com/Gatsby1s/keysprite/discussions)

---

**由 [MadouHub](https://github.com/madouhub) 用 ❤️ 制作**
