import Foundation

enum TemplateLibrary {
    static func starterScripts() -> [AutomationScript] {
        [
            AutomationScript(
                name: "Finder 启动演示",
                tags: ["模板", "Finder"],
                steps: [
                    AutomationStep(kind: .launchApplication(bundleIdentifier: "com.apple.finder")),
                    AutomationStep(kind: .wait(milliseconds: 1200)),
                ]
            ),
            AutomationScript(
                name: "复制粘贴演示",
                tags: ["模板", "快捷键"],
                steps: [
                    AutomationStep(kind: .keyPress(keyCode: 8, modifiers: KeyModifiers(command: true))),
                    AutomationStep(kind: .wait(milliseconds: 500)),
                    AutomationStep(kind: .keyPress(keyCode: 9, modifiers: KeyModifiers(command: true))),
                ]
            ),
            AutomationScript(
                name: "文本输入演示",
                tags: ["模板", "输入"],
                steps: [
                    AutomationStep(kind: .typeText("Hello from KeySprite Mac")),
                    AutomationStep(kind: .wait(milliseconds: 500)),
                    AutomationStep(kind: .keyPress(keyCode: 36, modifiers: KeyModifiers())),
                ]
            ),
            AutomationScript(
                name: "打开链接演示",
                tags: ["模板", "URL"],
                steps: [
                    AutomationStep(kind: .openURL("https://www.apple.com")),
                    AutomationStep(kind: .wait(milliseconds: 1500)),
                ]
            ),
            AutomationScript(
                name: "AppleScript 演示",
                tags: ["模板", "AppleScript"],
                steps: [
                    AutomationStep(kind: .runAppleScript("""
                    tell application "Finder"
                        activate
                    end tell
                    """)),
                    AutomationStep(kind: .wait(milliseconds: 1000)),
                ]
            ),
        ]
    }
}
