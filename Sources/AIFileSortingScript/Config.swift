import Foundation

struct WatchFolder: Codable {
    let path: String
    let rules: String
    let destinations: [String: String]
}

struct Config: Codable {
    let apiKeyEnvVar: String
    let logFile: String
    let model: String?
    let watchFolders: [WatchFolder]

    enum CodingKeys: String, CodingKey {
        case apiKeyEnvVar = "api_key_env_var"
        case logFile = "log_file"
        case model
        case watchFolders = "watch_folders"
    }
}

class ConfigManager {
    static func loadConfig(from path: String) throws -> Config {
        let expandedPath = NSString(string: path).expandingTildeInPath
        let data = try Data(contentsOf: URL(fileURLWithPath: expandedPath))
        let decoder = JSONDecoder()
        return try decoder.decode(Config.self, from: data)
    }
    
    static func defaultPath() -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return home.appendingPathComponent(".config/ai-file-sorter/config.json").path
    }
}
