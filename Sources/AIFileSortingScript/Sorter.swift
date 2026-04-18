import Foundation
import CryptoKit

final class ActionLogger: Sendable {
    private let logPath: URL
    
    init(path: String) {
        self.logPath = URL(fileURLWithPath: NSString(string: path).expandingTildeInPath)
        ensureLogExists()
    }
    
    private func ensureLogExists() {
        let dir = logPath.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if !FileManager.default.fileExists(atPath: logPath.path) {
            let header = "Timestamp,OriginalPath,DestinationPath,Category,Reason\n"
            try? header.write(to: logPath, atomically: true, encoding: .utf8)
        }
    }
    
    func log(originalPath: String, destinationPath: String, category: String, reason: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let line = "\(timestamp),\"\(originalPath)\",\"\(destinationPath)\",\"\(category)\",\"\(reason)\"\n"
        if let data = line.data(using: .utf8) {
            if let fileHandle = try? FileHandle(forWritingTo: logPath) {
                fileHandle.seekToEndOfFile()
                fileHandle.write(data)
                fileHandle.closeFile()
            }
        }
    }
}

actor Sorter {
    private let config: Config
    private let classifier: any Classifier
    private let logger: ActionLogger
    private var processingPaths: Set<String> = []
    
    init(config: Config, classifier: (any Classifier)? = nil) {
        self.config = config
        self.logger = ActionLogger(path: config.logFile)
        
        if let providedClassifier = classifier {
            self.classifier = providedClassifier
        } else {
            let apiKey = ProcessInfo.processInfo.environment[config.apiKeyEnvVar] ?? ""
            self.classifier = AIClassifier(apiKey: apiKey, modelName: config.model ?? "gemini-flash-latest")
        }
    }
    
    func handleNewFile(at url: URL) async {
        await self.processFile(at: url)
    }
    
    private func processFile(at url: URL) async {
        // Skip hidden files
        guard !url.lastPathComponent.hasPrefix(".") else { return }
        
        // De-duplication
        if processingPaths.contains(url.path) { return }
        processingPaths.insert(url.path)
        defer { processingPaths.remove(url.path) }
        
        // Find the watch folder config
        guard let watchFolder = config.watchFolders.first(where: { url.path.hasPrefix(NSString(string: $0.path).expandingTildeInPath) }) else {
            return
        }
        
        // Prevent infinite loops
        let fileDir = url.deletingLastPathComponent().path
        for destPathTilde in watchFolder.destinations.values {
            let expandedDest = NSString(string: destPathTilde).expandingTildeInPath
            if fileDir.hasPrefix(expandedDest) { return }
        }
        
        // Settle delay (skipped in unit tests if we want, but keeping for now)
        // For testing we might want to make this configurable, but let's keep it simple.
        try? await Task.sleep(nanoseconds: 100_000_000) // Reduced to 0.1s for faster tests
        
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        
        do {
            // Scan for existing project names
            var knownProjects: [String: [String]] = [:]
            for (key, path) in watchFolder.destinations {
                let expanded = NSString(string: path).expandingTildeInPath
                let contents = try? FileManager.default.contentsOfDirectory(atPath: expanded)
                knownProjects[key] = contents?.filter { !($0.hasPrefix(".")) } ?? []
            }
            
            await Logger.shared.info("Classifying: \(url.lastPathComponent)")
            let destinationKeys = Array(watchFolder.destinations.keys)
            
            guard let categoryResult = try await classifier.classify(
                fileName: url.lastPathComponent,
                rules: watchFolder.rules,
                destinations: destinationKeys,
                knownProjects: knownProjects
            ) else {
                await Logger.shared.error("Failed to classify \(url.lastPathComponent)")
                return
            }
            
            let parts = categoryResult.components(separatedBy: "/")
            let categoryKey = parts[0]
            let subFolder = parts.count > 1 ? parts.dropFirst().joined(separator: "/") : ""
            
            guard let baseDestPathTilde = watchFolder.destinations[categoryKey] else {
                await Logger.shared.error("Unknown category key '\(categoryKey)'")
                return
            }
            
            var destDir = URL(fileURLWithPath: NSString(string: baseDestPathTilde).expandingTildeInPath)
            if !subFolder.isEmpty {
                destDir = destDir.appendingPathComponent(subFolder)
            }
            
            try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
            let destURL = destDir.appendingPathComponent(url.lastPathComponent)
            
            // Duplicate Protection
            if FileManager.default.fileExists(atPath: destURL.path) {
                if let sourceData = try? Data(contentsOf: url),
                   let destData = try? Data(contentsOf: destURL) {
                    if SHA256.hash(data: sourceData) == SHA256.hash(data: destData) {
                        try? FileManager.default.removeItem(at: url)
                        logger.log(originalPath: url.path, destinationPath: destURL.path, category: categoryResult, reason: "Duplicate Deleted")
                        return
                    }
                }
            }
            
            var finalDestURL = destURL
            var count = 1
            while FileManager.default.fileExists(atPath: finalDestURL.path) {
                let fileName = url.deletingPathExtension().lastPathComponent
                let ext = url.pathExtension
                let suffix = ext.isEmpty ? "" : ".\(ext)"
                finalDestURL = destDir.appendingPathComponent("\(fileName) (\(count))\(suffix)")
                count += 1
            }
            
            try FileManager.default.moveItem(at: url, to: finalDestURL)
            await Logger.shared.info("Moved \(url.lastPathComponent) to \(finalDestURL.path)")
            logger.log(originalPath: url.path, destinationPath: finalDestURL.path, category: categoryResult, reason: "AI Project Sorter")
        } catch {
            await Logger.shared.error("Error: \(error)")
        }
    }
}
