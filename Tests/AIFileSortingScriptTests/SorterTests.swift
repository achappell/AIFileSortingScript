import XCTest
import CryptoKit
@testable import AIFileSortingScript

actor MockClassifier: Classifier {
    private var response: String? = "Toys/Pokemon/Pikachu"
    private var calls = 0
    
    func setResponse(_ resp: String?) {
        self.response = resp
    }
    
    func getCalls() -> Int {
        return calls
    }
    
    func classify(fileName: String, rules: String, destinations: [String], knownProjects: [String: [String]]) async throws -> String? {
        calls += 1
        return response
    }
}

final class SorterTests: XCTestCase {
    var tempDir: URL!
    var inbox: URL!
    var dest: URL!
    var logFile: URL!
    
    override func setUp() {
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        inbox = tempDir.appendingPathComponent("Inbox")
        dest = tempDir.appendingPathComponent("Dest")
        logFile = tempDir.appendingPathComponent("history.csv")
        
        try? FileManager.default.createDirectory(at: inbox, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
    }
    
    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
    }
    
    func testNestedMove() async throws {
        let config = Config(
            apiKeyEnvVar: "DUMMY",
            logFile: logFile.path,
            model: nil,
            watchFolders: [
                WatchFolder(path: inbox.path, rules: "Rules", destinations: ["Toys": dest.path])
            ]
        )
        
        let mock = MockClassifier()
        let sorter = Sorter(config: config, classifier: mock)
        
        let file = inbox.appendingPathComponent("pika.stl")
        try "content".write(to: file, atomically: true, encoding: .utf8)
        
        await sorter.handleNewFile(at: file)
        
        let finalPath = dest.appendingPathComponent("Pokemon/Pikachu/pika.stl")
        XCTAssertTrue(FileManager.default.fileExists(atPath: finalPath.path))
        let calls = await mock.getCalls()
        XCTAssertEqual(calls, 1)
    }
    
    func testCollisionRenaming() async throws {
        let config = Config(
            apiKeyEnvVar: "DUMMY",
            logFile: logFile.path,
            model: nil,
            watchFolders: [
                WatchFolder(path: inbox.path, rules: "Rules", destinations: ["Toys": dest.path])
            ]
        )
        
        let mock = MockClassifier()
        await mock.setResponse("Toys/Project")
        let sorter = Sorter(config: config, classifier: mock)
        
        // Create existing file in destination
        let projectDir = dest.appendingPathComponent("Project")
        try FileManager.default.createDirectory(at: projectDir, withIntermediateDirectories: true)
        try "old content".write(to: projectDir.appendingPathComponent("file.txt"), atomically: true, encoding: .utf8)
        
        // Create new file in inbox (different content)
        let file = inbox.appendingPathComponent("file.txt")
        try "new content".write(to: file, atomically: true, encoding: .utf8)
        
        await sorter.handleNewFile(at: file)
        
        XCTAssertTrue(FileManager.default.fileExists(atPath: projectDir.appendingPathComponent("file (1).txt").path))
    }
    
    func testDuplicateDetection() async throws {
        let config = Config(
            apiKeyEnvVar: "DUMMY",
            logFile: logFile.path,
            model: nil,
            watchFolders: [
                WatchFolder(path: inbox.path, rules: "Rules", destinations: ["Toys": dest.path])
            ]
        )
        
        let mock = MockClassifier()
        await mock.setResponse("Toys/Project")
        let sorter = Sorter(config: config, classifier: mock)
        
        let content = "identical content"
        let projectDir = dest.appendingPathComponent("Project")
        try FileManager.default.createDirectory(at: projectDir, withIntermediateDirectories: true)
        try content.write(to: projectDir.appendingPathComponent("file.txt"), atomically: true, encoding: .utf8)
        
        let file = inbox.appendingPathComponent("file.txt")
        try content.write(to: file, atomically: true, encoding: .utf8)
        
        await sorter.handleNewFile(at: file)
        
        // Should NOT create (1), should just delete from inbox
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: projectDir.appendingPathComponent("file (1).txt").path))
    }
    
    func testStressLoad() async throws {
        let config = Config(
            apiKeyEnvVar: "DUMMY",
            logFile: logFile.path,
            model: nil,
            watchFolders: [
                WatchFolder(path: inbox.path, rules: "Rules", destinations: ["Toys": dest.path])
            ]
        )
        
        let mock = MockClassifier()
        await mock.setResponse("Toys/StressTest")
        let sorter = Sorter(config: config, classifier: mock)
        
        let count = 100
        var files: [URL] = []
        for i in 0..<count {
            let file = inbox.appendingPathComponent("file_\(i).txt")
            try "content \(i)".write(to: file, atomically: true, encoding: .utf8)
            files.append(file)
        }
        
        // Trigger all 100 concurrently
        await withTaskGroup(of: Void.self) { group in
            for file in files {
                group.addTask {
                    await sorter.handleNewFile(at: file)
                }
            }
        }
        
        // Verify all 100 moved
        let projectDir = dest.appendingPathComponent("StressTest")
        let movedFiles = try FileManager.default.contentsOfDirectory(atPath: projectDir.path)
        XCTAssertEqual(movedFiles.count, count)
    }
}
