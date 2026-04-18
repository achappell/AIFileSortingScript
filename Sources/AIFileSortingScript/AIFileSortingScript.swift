import Foundation
import OSLog

class Logger {
    static let shared = Logger()
    private let logger = os.Logger(subsystem: "com.user.aifilesorter", category: "daemon")
    
    func info(_ message: String) {
        logger.info("\(message)")
        print("[INFO] \(message)")
    }
    
    func error(_ message: String) {
        logger.error("\(message)")
        print("[ERROR] \(message)")
    }
}

@main
struct AIFileSortingScript {
    static func main() async {
        Logger.shared.info("AI File Sorter Daemon starting...")
        
        let configPath = ConfigManager.defaultPath()
        
        // Ensure config directory exists
        let configDir = URL(fileURLWithPath: configPath).deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: configDir, withIntermediateDirectories: true)
        
        do {
            let config = try ConfigManager.loadConfig(from: configPath)
            Logger.shared.info("Loaded configuration for \(config.watchFolders.count) folders.")
            
            let sorter = Sorter(config: config)
            let pathsToWatch = config.watchFolders.map { $0.path }
            
            let monitor = FileMonitor(paths: pathsToWatch) { url in
                sorter.handleNewFile(at: url)
            }
            
            monitor.start()
            Logger.shared.info("File monitor started on paths: \(pathsToWatch)")
            
            // Run the current run loop to keep the process alive and handle FSEvents callbacks
            RunLoop.current.run()
        } catch {
            Logger.shared.error("Failed to load config from \(configPath): \(error)")
            Logger.shared.info("Please create a valid config.json at \(configPath)")
        }
    }
}
