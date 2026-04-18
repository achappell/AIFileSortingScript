import XCTest
@testable import AIFileSorting

final class LogModelTests: XCTestCase {
    
    @MainActor
    func testTreeBuilding() async {
        let model = LogModel()
        
        let entries = [
            LogEntry(timestamp: Date(), originalPath: "f1.stl", destinationPath: "/d/f1.stl", category: "Toys/Pokemon/Pikachu", reason: "Test"),
            LogEntry(timestamp: Date(), originalPath: "f2.stl", destinationPath: "/d/f2.stl", category: "Toys/Pokemon/Charmander", reason: "Test"),
            LogEntry(timestamp: Date(), originalPath: "f3.stl", destinationPath: "/d/f3.stl", category: "Household/Tools", reason: "Test")
        ]
        
        model.entries = entries
        let tree = model.buildTree(from: entries)
        
        XCTAssertEqual(tree.count, 2, "Should have 2 top level categories: Toys and Household")
        
        let toysNode = tree.first(where: { $0.name == "Toys" })
        XCTAssertNotNil(toysNode)
        XCTAssertEqual(toysNode?.count, 2)
        XCTAssertEqual(toysNode?.children?.count, 1, "Toys should have 1 child: Pokemon")
        
        let pokemonNode = toysNode?.children?.first(where: { $0.name == "Pokemon" })
        XCTAssertEqual(pokemonNode?.children?.count, 2, "Pokemon should have Pikachu and Charmander")
    }
    
    func testTreeBuildingPerformance() {
        let model = LogModelPerformanceWrapper()
        var largeEntries: [LogEntry] = []
        
        // Generate 10,000 entries across various categories
        for i in 0..<10000 {
            let cat = i % 2 == 0 ? "Toys/Pokemon/Pika_\(i % 10)" : "Household/Kitchen/Tool_\(i % 5)"
            largeEntries.append(LogEntry(timestamp: Date(), originalPath: "file\(i).stl", destinationPath: "/d/file\(i).stl", category: cat, reason: "Perf Test"))
        }
        
        measure {
            let _ = model.buildTreeManual(from: largeEntries)
        }
    }
}

// A simple non-MainActor wrapper to allow measuring performance of the tree logic
class LogModelPerformanceWrapper {
    func buildTreeManual(from entries: [LogEntry]) -> [DestinationNode] {
        class TempNode {
            let name: String
            let fullPath: String
            var count: Int = 0
            var children: [String: TempNode] = [:]
            var examplePath: String?
            init(name: String, fullPath: String) { self.name = name; self.fullPath = fullPath }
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
}
