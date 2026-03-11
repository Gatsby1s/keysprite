import Foundation
import UniformTypeIdentifiers

final class ScriptStore {
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let scriptsDirectory: URL

    init(fileManager: FileManager = .default) {
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        self.encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder.dateDecodingStrategy = .iso8601

        let baseDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        self.scriptsDirectory = baseDirectory
            .appendingPathComponent("KeySpriteMac", isDirectory: true)
            .appendingPathComponent("Scripts", isDirectory: true)

        try? fileManager.createDirectory(at: scriptsDirectory, withIntermediateDirectories: true)
    }

    var directoryURL: URL {
        scriptsDirectory
    }

    func loadScripts() -> [AutomationScript] {
        let fileURLs = (try? FileManager.default.contentsOfDirectory(
            at: scriptsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        let scripts = fileURLs.compactMap { url -> AutomationScript? in
            guard let data = try? Data(contentsOf: url) else {
                return nil
            }

            return try? decoder.decode(AutomationScript.self, from: data)
        }

        return scripts.sorted { $0.updatedAt > $1.updatedAt }
    }

    func save(script: AutomationScript) throws {
        let data = try encoder.encode(script)
        try data.write(to: url(for: script.id), options: .atomic)
    }

    func encodedData(for script: AutomationScript) throws -> Data {
        try encoder.encode(script)
    }

    func decodeScript(from data: Data) throws -> AutomationScript {
        try decoder.decode(AutomationScript.self, from: data)
    }

    func export(script: AutomationScript, to url: URL) throws {
        let data = try encodedData(for: script)
        try data.write(to: url, options: .atomic)
    }

    func delete(scriptID: UUID) throws {
        let url = url(for: scriptID)
        if FileManager.default.fileExists(atPath: url.path()) {
            try FileManager.default.removeItem(at: url)
        }
    }

    static var supportedTypes: [UTType] {
        [.json]
    }

    private func url(for scriptID: UUID) -> URL {
        scriptsDirectory.appendingPathComponent("\(scriptID.uuidString).keysprite.json", isDirectory: false)
    }
}
