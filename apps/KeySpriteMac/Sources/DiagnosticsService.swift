import AppKit
import Foundation

struct DiagnosticsService {
    func snapshot(scriptsDirectoryPath: String, templateCount: Int) -> [DiagnosticItem] {
        let frontmostApp = NSWorkspace.shared.frontmostApplication
        let mouseLocation = NSEvent.mouseLocation
        let osVersion = ProcessInfo.processInfo.operatingSystemVersion
        let buildVersion = ProcessInfo.processInfo.operatingSystemVersionString

        return [
            DiagnosticItem(
                id: "os",
                title: "系统版本",
                value: "\(osVersion.majorVersion).\(osVersion.minorVersion).\(osVersion.patchVersion)",
                detail: buildVersion
            ),
            DiagnosticItem(
                id: "displays",
                title: "显示器数量",
                value: "\(NSScreen.screens.count)",
                detail: "多屏和缩放会影响坐标录制的稳定性。"
            ),
            DiagnosticItem(
                id: "mouse",
                title: "当前鼠标位置",
                value: "(\(Int(mouseLocation.x)), \(Int(mouseLocation.y)))",
                detail: "手动追加点击步骤时会读取此位置。"
            ),
            DiagnosticItem(
                id: "frontmost-app",
                title: "前台应用",
                value: frontmostApp?.localizedName ?? "未知",
                detail: frontmostApp?.bundleIdentifier ?? "未获取到 Bundle ID"
            ),
            DiagnosticItem(
                id: "scripts-path",
                title: "脚本目录",
                value: scriptsDirectoryPath,
                detail: "脚本默认保存在本地 Application Support 下。"
            ),
            DiagnosticItem(
                id: "templates",
                title: "图片模板数",
                value: "\(templateCount)",
                detail: "用于图片等待和图片点击步骤。"
            ),
        ]
    }
}
