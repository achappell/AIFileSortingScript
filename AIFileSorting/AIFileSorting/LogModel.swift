import Foundation
import SwiftUI
import Combine

struct LogEntry: Identifiable, Sendable {
    let id = UUID()
    let timestamp: Date
    let originalPath: String
    let destinationPath: String
    let category: String
    let reason: String
    
    var fileName: String {
        URL(fileURLWithPath: originalPath).lastPathComponent
    }
}

struct DestinationNode: Identifiable {
    let id = UUID()
    let name: String
    let fullCategoryPath: String
    var count: Int
    var children: [DestinationNode]?
    var exampleDestinationPath: String?
}

@MainActor
class LogModel: ObservableObject {
    @Published var entries: [LogEntry] = []
    @Published var isLoading = false
    @Published var destinationTree: [DestinationNode] = []
    
    private var logPath: String {
        let userName = NSUserName()
        return "/Users/\(userName)/.local/share/ai-file-sorter/3dprinting_log.csv"
    }
    
    func loadLogs() async {
        isLoading = true
        let path = self.logPath
        let url = URL(fileURLWithPath: path)
        
        do {
            let data = try Data(contentsOf: url)
            guard let content = String(data: data, encoding: .utf8) else {
                self.isLoading = false
                return
            }
            
            let lines = content.components(separatedBy: .newlines).dropFirst()
            let dateFormatter = ISO8601DateFormatter()
            var newEntries: [LogEntry] = []
            
            for line in lines {
                if line.trimmingCharacters(in: .whitespaces).isEmpty { continue }
                let parts = self.parseCSVLine(line)
                if parts.count >= 5 {
                    let timestamp = dateFormatter.date(from: parts[0]) ?? Date()
                    newEntries.append(LogEntry(
                        timestamp: timestamp,
                        originalPath: parts[1],
                        destinationPath: parts[2],
                        category: parts[3],
                        reason: parts[4]
                    ))
                }
            }
            
            self.entries = newEntries.sorted(by: { $0.timestamp > $1.timestamp })
            self.destinationTree = self.buildTree(from: newEntries)
            self.isLoading = false
        } catch {
            print("Error loading logs: \(error)")
            self.isLoading = false
        }
    }
    
    func showInFinder(path: String) {
        let url = URL(fileURLWithPath: path)
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
    
    func showFolderInFinder(node: DestinationNode) {
        if let path = node.exampleDestinationPath {
            let url = URL(fileURLWithPath: path)
            let folderURL = url.deletingLastPathComponent()
            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: folderURL.path)
        }
    }

    func buildTree(from entries: [LogEntry]) -> [DestinationNode] {
        class TempNode {
            let name: String
            let fullPath: String
            var count: Int = 0
            var children: [String: TempNode] = [:]
            var examplePath: String?
            
            init(name: String, fullPath: String) {
                self.name = name
                self.fullPath = fullPath
            }
            
            func toDestinationNode() -> DestinationNode {
                return DestinationNode(
                    name: name,
                    fullCategoryPath: fullPath,
                    count: count,
                    children: children.isEmpty ? nil : children.values.map { $0.toDestinationNode() }.sorted(by: { $0.count > $1.count }),
                    exampleDestinationPath: examplePath
                )
            }
        }
        
        let root = TempNode(name: "Root", fullPath: "")
        
        for entry in entries {
            let parts = entry.category.components(separatedBy: "/")
            var current = root
            var currentPath = ""
            
            for part in parts {
                if !currentPath.isEmpty { currentPath += "/" }
                currentPath += part
                
                if let existing = current.children[part] {
                    current = existing
                } else {
                    let newNode = TempNode(name: part, fullPath: currentPath)
                    newNode.examplePath = entry.destinationPath
                    current.children[part] = newNode
                    current = newNode
                }
                current.count += 1
            }
        }
        
        return root.children.values.map { $0.toDestinationNode() }.sorted(by: { $0.count > $1.count })
    }
    
    private func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var currentPart = ""
        var inQuotes = false
        for char in line {
            if char == "\"" { inQuotes.toggle() }
            else if char == "," && !inQuotes {
                result.append(currentPart)
                currentPart = ""
            } else {
                currentPart.append(char)
            }
        }
        result.append(currentPart)
        return result
    }
    
    var todayCount: Int {
        let today = Calendar.current.startOfDay(for: Date())
        return entries.filter { Calendar.current.isDate($0.timestamp, inSameDayAs: today) }.count
    }
    
    var totalCount: Int { entries.count }
    
    var lastSevenDaysActivity: [(Date, Int)] {
        let calendar = Calendar.current
        var activity: [(Date, Int)] = []
        for i in 0..<7 {
            if let date = calendar.date(byAdding: .day, value: -i, to: Date()) {
                let startOfDay = calendar.startOfDay(for: date)
                let count = entries.filter { calendar.isDate($0.timestamp, inSameDayAs: startOfDay) }.count
                activity.append((startOfDay, count))
            }
        }
        return activity.reversed()
    }
}
