# Contributing to KeySprite

Thank you for your interest in contributing to KeySprite! This document provides guidelines for contributing to the project.

## Code of Conduct

Be respectful, constructive, and professional. We're building this together.

## How to Contribute

### Reporting Bugs

1. Check if the bug has already been reported in [Issues](https://github.com/madouhub/keysprite/issues)
2. If not, create a new issue with:
   - Clear title and description
   - Steps to reproduce
   - Expected vs actual behavior
   - macOS version and KeySprite version
   - Screenshots or logs if applicable

### Suggesting Features

1. Check [existing feature requests](https://github.com/madouhub/keysprite/issues?q=is%3Aissue+is%3Aopen+label%3Aenhancement)
2. Create a new issue with:
   - Clear use case description
   - Why this feature would be useful
   - Proposed implementation (optional)

### Pull Requests

1. **Fork the repository**
2. **Create a feature branch**: `git checkout -b feature/your-feature-name`
3. **Make your changes**:
   - Follow Swift style guidelines
   - Add tests for new functionality
   - Update documentation if needed
4. **Commit with clear messages**: `git commit -m "Add feature: description"`
5. **Push to your fork**: `git push origin feature/your-feature-name`
6. **Open a Pull Request** with:
   - Description of changes
   - Related issue number (if applicable)
   - Screenshots/videos for UI changes

## Development Setup

```bash
# Clone your fork
git clone https://github.com/YOUR_USERNAME/keysprite.git
cd keysprite

# Open in Xcode
open apps/KeySpriteMac/Package.swift

# Or build from command line
cd apps/KeySpriteMac
swift build
swift test
```

## Code Style

- Follow [Swift API Design Guidelines](https://swift.org/documentation/api-design-guidelines/)
- Use meaningful variable and function names
- Add comments for complex logic
- Keep functions focused and small
- Write unit tests for new features

## Testing

```bash
cd apps/KeySpriteMac
swift test
```

## Project Structure

```
keysprite/
├── apps/KeySpriteMac/       # Main application
│   ├── Sources/             # Source code
│   │   ├── Models.swift     # Data models
│   │   ├── EventRecorder.swift
│   │   ├── AutomationRunner.swift
│   │   └── ...
│   └── Tests/               # Unit tests
├── core/                    # Shared automation engine
├── docs/                    # Documentation
└── scripts/                 # Build scripts
```

## Areas for Contribution

### High Priority
- [ ] Improve image matching accuracy
- [ ] Add more Accessibility selectors
- [ ] Enhance error handling and recovery
- [ ] Performance optimization for large scripts

### Medium Priority
- [ ] Script import/export formats
- [ ] Plugin system architecture
- [ ] Localization (i18n)
- [ ] Dark mode improvements

### Good First Issues
- [ ] Documentation improvements
- [ ] UI polish and bug fixes
- [ ] Example scripts
- [ ] Unit test coverage

## Questions?

- Open a [Discussion](https://github.com/madouhub/keysprite/discussions)
- Check existing [Issues](https://github.com/madouhub/keysprite/issues)

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
