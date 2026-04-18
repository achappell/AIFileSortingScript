import Foundation

protocol Classifier: Sendable {
    func classify(fileName: String, rules: String, destinations: [String], knownProjects: [String: [String]]) async throws -> String?
}

final class AIClassifier: Classifier {
    private let apiKey: String
    private let modelName: String
    private let endpointBase = "https://generativelanguage.googleapis.com/v1beta/models/"
    
    init(apiKey: String, modelName: String = "gemini-flash-latest") {
        self.apiKey = apiKey
        self.modelName = modelName
    }
    
    func classify(fileName: String, rules: String, destinations: [String], knownProjects: [String: [String]]) async throws -> String? {
        if apiKey.isEmpty {
            throw NSError(domain: "AIClassifier", code: 401, userInfo: [NSLocalizedDescriptionKey: "API Key is empty. Check your environment variables."])
        }
        
        var existingContext = ""
        if !knownProjects.isEmpty {
            existingContext = "\n\nExisting Projects found in destinations:\n"
            for (category, projects) in knownProjects {
                if !projects.isEmpty {
                    existingContext += "- \(category): \(projects.joined(separator: ", "))\n"
                }
            }
            existingContext += "\nIf one of these existing projects is a good match, use that exact name for the ProjectName part of your response."
        }
        
        let prompt = """
        I have a file named "\(fileName)".
        Categorize this file into one of the following destination keys: \(destinations.joined(separator: ", ")).
        
        Rules: \(rules)\(existingContext)
        
        Return ONLY the key of the destination category and the project name in the format "Category/ProjectName" (or "Category/Collection/Project"). No other text.
        """
        
        let requestBody: [String: Any] = [
            "contents": [[
                "parts": [["text": prompt]]
            ]]
        ]
        
        let urlString = "\(endpointBase)\(modelName):generateContent?key=\(apiKey)"
        guard let url = URL(string: urlString) else {
            throw NSError(domain: "AIClassifier", code: 400, userInfo: [NSLocalizedDescriptionKey: "Invalid URL generated: \(urlString)"])
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.addValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse, (200...299).contains(httpResponse.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? "No response body"
            throw NSError(domain: "AIClassifier", code: 1, userInfo: [NSLocalizedDescriptionKey: "API Error (\((response as? HTTPURLResponse)?.statusCode ?? 0)): \(body)"])
        }
        
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        if let candidates = json?["candidates"] as? [[String: Any]],
           let firstCandidate = candidates.first,
           let content = firstCandidate["content"] as? [String: Any],
           let parts = content["parts"] as? [[String: Any]],
           let firstPart = parts.first,
           let text = firstPart["text"] as? String {
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        
        return nil
    }
}
