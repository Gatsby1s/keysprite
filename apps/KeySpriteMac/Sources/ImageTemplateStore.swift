import Foundation
import UniformTypeIdentifiers

final class ImageTemplateStore {
    private let templatesDirectory: URL

    init(fileManager: FileManager = .default) {
        let baseDirectory = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        self.templatesDirectory = baseDirectory
            .appendingPathComponent("KeySpriteMac", isDirectory: true)
            .appendingPathComponent("Templates", isDirectory: true)

        try? fileManager.createDirectory(at: templatesDirectory, withIntermediateDirectories: true)
    }

    var directoryURL: URL {
        templatesDirectory
    }

    func listTemplates() -> [ImageTemplateAsset] {
        let urls = (try? FileManager.default.contentsOfDirectory(
            at: templatesDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )) ?? []

        let assets = urls.compactMap { url -> ImageTemplateAsset? in
            let stem = url.deletingPathExtension().lastPathComponent
            let parts = stem.split(separator: "__", maxSplits: 1).map(String.init)
            guard let first = parts.first, let id = UUID(uuidString: first) else {
                return nil
            }

            let name = parts.count > 1 ? parts[1] : "模板 \(id.uuidString.prefix(6))"
            return ImageTemplateAsset(id: id, name: name.replacingOccurrences(of: "_", with: " "), fileURL: url)
        }

        return assets.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func importTemplate(from sourceURL: URL, preferredName: String? = nil) throws -> ImageTemplateAsset {
        let id = UUID()
        let ext = sourceURL.pathExtension.isEmpty ? "png" : sourceURL.pathExtension.lowercased()
        let name = sanitize(preferredName ?? sourceURL.deletingPathExtension().lastPathComponent)
        let destinationURL = templatesDirectory.appendingPathComponent("\(id.uuidString)__\(name).\(ext)")

        if FileManager.default.fileExists(atPath: destinationURL.path()) {
            try FileManager.default.removeItem(at: destinationURL)
        }

        try FileManager.default.copyItem(at: sourceURL, to: destinationURL)
        return ImageTemplateAsset(id: id, name: name, fileURL: destinationURL)
    }

    func deleteTemplate(id: UUID) throws {
        if let asset = listTemplates().first(where: { $0.id == id }) {
            try FileManager.default.removeItem(at: asset.fileURL)
        }
    }

    func asset(withID id: UUID) -> ImageTemplateAsset? {
        listTemplates().first(where: { $0.id == id })
    }

    static var supportedTypes: [UTType] {
        [.png, .jpeg, .tiff, .image]
    }

    private func sanitize(_ value: String) -> String {
        let cleaned = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: "__", with: "_")
            .replacingOccurrences(of: " ", with: "_")

        return cleaned.isEmpty ? "template" : cleaned
    }
}
