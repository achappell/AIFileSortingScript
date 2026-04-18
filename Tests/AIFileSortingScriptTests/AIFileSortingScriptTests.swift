import XCTest
import CryptoKit
@testable import AIFileSortingScript

final class AIFileSortingScriptTests: XCTestCase {
    
    func testConfigParsing() throws {
        let json = """
        {
            "api_key_env_var": "TEST_KEY",
            "model": "gemini-pro",
            "log_file": "~/test.csv",
            "watch_folders": [
                {
                    "path": "~/Inbox",
                    "rules": "Sort things",
                    "destinations": {"Test": "~/Dest"}
                }
            ]
        }
        """.data(using: .utf8)!
        
        let decoder = JSONDecoder()
        let config = try decoder.decode(Config.self, from: json)
        
        XCTAssertEqual(config.apiKeyEnvVar, "TEST_KEY")
        XCTAssertEqual(config.model, "gemini-pro")
        XCTAssertEqual(config.watchFolders.count, 1)
        XCTAssertEqual(config.watchFolders[0].destinations["Test"], "~/Dest")
    }
    
    func testDuplicateHashing() throws {
        let text1 = "Hello World"
        let text2 = "Hello World"
        let text3 = "Different Content"
        
        let data1 = text1.data(using: .utf8)!
        let data2 = text2.data(using: .utf8)!
        let data3 = text3.data(using: .utf8)!
        
        let hash1 = SHA256.hash(data: data1)
        let hash2 = SHA256.hash(data: data2)
        let hash3 = SHA256.hash(data: data3)
        
        XCTAssertEqual(hash1, hash2, "Identical content should have identical hashes")
        XCTAssertNotEqual(hash1, hash3, "Different content should have different hashes")
    }
    
    func testActionLogger() throws {
        let tempLog = FileManager.default.temporaryDirectory.appendingPathComponent("test_log.csv")
        try? FileManager.default.removeItem(at: tempLog)
        
        let logger = ActionLogger(path: tempLog.path)
        logger.log(originalPath: "/src/file.txt", destinationPath: "/dst/file.txt", category: "Test", reason: "Unit Test")
        
        let content = try String(contentsOf: tempLog)
        XCTAssertTrue(content.contains("Timestamp,OriginalPath,DestinationPath,Category,Reason"))
        XCTAssertTrue(content.contains("/src/file.txt"))
        XCTAssertTrue(content.contains("Unit Test"))
        
        try? FileManager.default.removeItem(at: tempLog)
    }
}
