import Foundation

class ActionLogger {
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

class Sorter {
    private let config: Config
    private let classifier: AIClassifier
    private let logger: ActionLogger
    
    init(config: Config) {
        self.config = config
        let apiKey = ProcessInfo.processInfo.environment[config.apiKeyEnvVar] ?? ""
        self.classifier = AIClassifier(apiKey: apiKey)
        self.logger = ActionLogger(path: config.logFile)
    }
    
    func handleNewFile(at url: URL) {
        // Skip directories and hidden files
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), !isDir.boolValue else { return }
        guard !url.lastPathComponent.hasPrefix(".") else { return }
        
        // Find the watch folder config
        guard let watchFolder = config.watchFolders.first(where: { url.path.hasPrefix(NSString(string: $0.path).expandingTildeInPath) }) else {
            return
        }
        
        Task {
            do {
                Logger.shared.info("Classifying: \(url.lastPathComponent)")
                let destinationKeys = Array(watchFolder.destinations.keys)
                guard let category = try await classifier.classify(fileName: url.lastPathComponent, rules: watchFolder.rules, destinations: destinationKeys) else {
                    Logger.shared.error("Failed to classify \(url.lastPathComponent)")
                    return
                }
                
                guard let destPathTilde = watchFolder.destinations[category] else {
                    Logger.shared.error("Unknown category '\(category)' for file \(url.lastPathComponent)")
                    return
                }
                
                let destDir = URL(fileURLWithPath: NSString(string: destPathTilde).expandingTildeInPath)
                try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
                
                let destURL = destDir.appendingPathComponent(url.lastPathComponent)
                
                // Handle name collisions
                var finalDestURL = destURL
                var count = 1
                while FileManager.default.fileExists(atPath: finalDestURL.path) {
                    let fileName = url.deletingPathExtension().lastPathComponent
                    let ext = url.pathExtension
                    finalDestURL = destDir.appendingPathComponent("\(fileName) (\(count)).\(ext)")
                    count += 1
                }
                
                try FileManager.default.moveItem(at: url, to: finalDestURL)
                Logger.shared.info("Moved \(url.lastPathComponent) to \(finalDestURL.path)")
                
                logger.log(originalPath: url.path, destinationPath: finalDestURL.path, category: category, reason: "AI Classified")
            } catch {
                Logger.shared.error("Error processing \(url.lastPathComponent): \(error)")
            }
        }
    }
}
