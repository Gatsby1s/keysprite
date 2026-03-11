# KeySprite

> A modern macOS automation tool. Record, replay, and automate your repetitive tasks with native Swift.

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![macOS](https://img.shields.io/badge/macOS-13.0+-blue.svg)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.9+-orange.svg)](https://swift.org)

English | [简体中文](README.zh-CN.md)

## Why KeySprite?

Tired of repetitive tasks on macOS? KeySprite is an open-source automation tool that lets you:

- 🎬 **Record** mouse & keyboard actions
- 🔄 **Replay** them with one click or hotkey
- 🖼️ **Find UI elements** by image, OCR, or Accessibility API
- 🐛 **Debug** with step-by-step execution
- 🔒 **100% local** - no cloud, no tracking, no telemetry

Built with modern Swift + SwiftUI. MIT licensed.

## Features

### Core Automation
- Record and replay mouse clicks, drags, keyboard input
- Support for multiple selection strategies:
  - **Coordinate-based**: Absolute or relative positioning
  - **Image matching**: Template-based UI element detection
  - **OCR**: Text recognition with Vision framework
  - **Accessibility**: Native macOS UI element targeting

### Script Management
- Visual script editor with drag-and-drop
- Variables, loops, and conditional logic
- Script library with tags and search
- Import/export scripts

### Debugging & Logging
- Step-by-step execution
- Visual highlighting of target elements
- Detailed execution logs with screenshots
- Retry and recovery mechanisms

### Advanced Features
- Global hotkey support
- Scheduled execution
- Multi-display support
- Template library for reusable UI elements

## Installation

### Requirements
- macOS 13.0 (Ventura) or later
- Xcode 15.0+ (for building from source)

### Build from Source

```bash
git clone https://github.com/madouhub/keysprite.git
cd keysprite
cd apps/KeySpriteMac
swift build
```

### Permissions

KeySprite requires the following macOS permissions:
- **Accessibility**: To send input and read UI elements
- **Input Monitoring**: To record keyboard and mouse events
- **Screen Recording**: For image matching and OCR
- **Automation**: To control other applications

The app will guide you through granting these permissions on first launch.

## Quick Start

1. **Launch KeySprite**
2. **Grant required permissions** when prompted
3. **Create a new script**
4. **Click "Record"** and perform your actions
5. **Stop recording** and save your script
6. **Replay** with one click or assign a hotkey

## Use Cases

- Automate repetitive web form filling
- Batch file operations in Finder
- Scheduled data entry tasks
- Browser automation for testing
- Desktop application workflows
- Screen scraping and data extraction

## Architecture

```
keysprite/
├── apps/KeySpriteMac/       # Main macOS application
│   ├── Sources/             # Swift source files
│   └── Tests/               # Unit tests
├── core/                    # Shared automation engine
├── docs/                    # Documentation
│   ├── PRD.md              # Product requirements
│   └── DEVELOPMENT_PLAN.md # Development roadmap
└── scripts/                 # Build and utility scripts
```

## Technology Stack

- **UI**: SwiftUI + AppKit
- **Automation**: Accessibility API, CGEvent, Apple Events
- **Image Processing**: Vision framework (OCR), Core Image
- **Screen Capture**: ScreenCaptureKit
- **Storage**: SQLite for scripts and logs

## Roadmap

- [x] Basic recording and playback
- [x] Image matching and OCR
- [x] Script editor with visual steps
- [x] Debugging and logging
- [ ] Script marketplace (community-driven)
- [ ] Plugin system for custom actions
- [ ] Cloud sync (optional, privacy-first)
- [ ] iOS companion app for remote triggering

## Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

### Development Setup

```bash
# Clone the repository
git clone https://github.com/madouhub/keysprite.git
cd keysprite

# Open in Xcode
open apps/KeySpriteMac/Package.swift

# Or build from command line
cd apps/KeySpriteMac
swift build
swift test
```

## Comparison with Alternatives

| Feature | KeySprite | AutoHotkey | Hammerspoon | Keyboard Maestro |
|---------|-----------|------------|-------------|------------------|
| Platform | macOS | Windows | macOS | macOS |
| Open Source | ✅ | ✅ | ✅ | ❌ |
| Visual Editor | ✅ | ❌ | ❌ | ✅ |
| Image Matching | ✅ | ✅ | ❌ | ✅ |
| OCR | ✅ | ❌ | ❌ | ✅ |
| Price | Free | Free | Free | $36 |

## License

MIT License - see [LICENSE](LICENSE) for details.

## Acknowledgments

- Inspired by AutoHotkey and Keyboard Maestro
- Built with Apple's native frameworks
- Community-driven development

## Support

- 🐛 [Report bugs](https://github.com/madouhub/keysprite/issues)
- 💡 [Request features](https://github.com/madouhub/keysprite/issues)
- 💬 [Discussions](https://github.com/madouhub/keysprite/discussions)

---

**Made with ❤️ by [MadouHub](https://github.com/madouhub)**
