import Foundation

@MainActor
final class LogStore: ObservableObject {
    @Published private(set) var entries: [LogEntry] = []

    private let logsDirectory: URL
    private var currentRunLines: [String] = []
    private(set) var currentRunURL: URL?

    init(fileManager: FileManager = .default) {
        let baseDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        self.logsDirectory = baseDirectory
            .appendingPathComponent("KeySpriteMac", isDirectory: true)
            .appendingPathComponent("Logs", isDirectory: true)

        try? fileManager.createDirectory(at: logsDirectory, withIntermediateDirectories: true)
    }

    func beginRun(named scriptName: String) {
        currentRunLines = []
        let filename = Self.filenameDateFormatter.string(from: Date()) + "-\(safe(scriptName)).log"
        currentRunURL = logsDirectory.appendingPathComponent(filename)
        entries = []
        append(level: .info, message: "开始运行脚本：\(scriptName)")
    }

    func append(level: LogEntry.Level, message: String) {
        let entry = LogEntry(level: level, message: message)
        entries.insert(entry, at: 0)

        let renderedLine = "[\(Self.lineDateFormatter.string(from: entry.timestamp))] [\(entry.level.rawValue)] \(entry.message)"
        currentRunLines.append(renderedLine)

        guard let currentRunURL else {
            return
        }

        let content = currentRunLines.joined(separator: "\n")
        try? content.write(to: currentRunURL, atomically: true, encoding: .utf8)
    }

    func clearVisibleEntries() {
        entries = []
    }

    private func safe(_ value: String) -> String {
        value
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: " ", with: "_")
    }

    private static let filenameDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter
    }()

    private static let lineDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()
}
