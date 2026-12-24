import Foundation

public struct InstalledRuntimes: Sendable, Equatable {
    public let ollamaPath: String?
    public let mlxPythonPath: String?
    public let llamaServerPath: String?
    public let hfCLIPath: String?

    public init(
        ollamaPath: String?,
        mlxPythonPath: String?,
        llamaServerPath: String?,
        hfCLIPath: String? = nil
    ) {
        self.ollamaPath = ollamaPath
        self.mlxPythonPath = mlxPythonPath
        self.llamaServerPath = llamaServerPath
        self.hfCLIPath = hfCLIPath
    }

    public var hasAnyRuntime: Bool {
        ollamaPath != nil || mlxPythonPath != nil || llamaServerPath != nil
    }
}

public enum LaunchEngine: String, Sendable, Equatable {
    case mlx = "Apple MLX"
    case ollama = "Ollama"
    case llamaCpp = "llama.cpp"
}

public struct SafeLaunchPlan: Sendable, Equatable {
    public let engine: LaunchEngine
    public let shellCommand: String
    public let environment: [String: String]
    public let apiBaseURL: String
    public let modelIdentifier: String
    public let safeContextLength: Int
}

public struct PullProgress: Sendable, Equatable {
    public let status: String
    public let fractionCompleted: Double?
    public let completedBytes: Int64
    public let totalBytes: Int64

    public init(status: String, fractionCompleted: Double?, completedBytes: Int64 = 0, totalBytes: Int64 = 0) {
        self.status = status
        self.fractionCompleted = fractionCompleted
        self.completedBytes = completedBytes
        self.totalBytes = totalBytes
    }
}

public struct RuntimeManager: Sendable {
    public init() {}

    public func detectRuntimes() -> InstalledRuntimes {
        let home = NSHomeDirectory()
        let searchDirs = [
            "/usr/local/bin",
            "/opt/homebrew/bin",
            "/usr/bin",
            (home as NSString).appendingPathComponent(".local/bin"),
            (home as NSString).appendingPathComponent(".local/pipx/venvs/mlx-lm/bin"),
            "/Library/Frameworks/Python.framework/Versions/3.12/bin",
            "/Library/Frameworks/Python.framework/Versions/3.11/bin"
        ]

        let ollama = findExecutable(named: "ollama", extraDirs: searchDirs)
        let llamaServer = findExecutable(named: "llama-server", extraDirs: searchDirs)
        let mlxCLI = findExecutable(named: "mlx_lm.server", extraDirs: searchDirs)
        let hfCLI = findExecutable(named: "huggingface-cli", extraDirs: searchDirs)
            ?? findExecutable(named: "hf", extraDirs: searchDirs)
        return InstalledRuntimes(
            ollamaPath: ollama,
            mlxPythonPath: mlxCLI,
            llamaServerPath: llamaServer,
            hfCLIPath: hfCLI
        )
    }

    public func buildSafeLaunchPlan(
        assessment: ModelFitAssessment,
        runtimes: InstalledRuntimes,
        port: Int = 11434
    ) -> SafeLaunchPlan {
        let model = assessment.model
        let safeCtx = min(assessment.options.contextLength, assessment.recommendedMaxContext)
        let kvFlag = assessment.options.kvQuantization

        if assessment.options.preferMLX,
           let mlxRepo = model.mlxRepo,
           (runtimes.mlxPythonPath != nil || (model.format == .mlx && model.ollamaTag == nil)) {
            let bin = runtimes.mlxPythonPath ?? "mlx_lm.server"
            let cmd = "\(bin) --model \(mlxRepo) --port \(port) --max-tokens 2048"
            return SafeLaunchPlan(
                engine: .mlx,
                shellCommand: cmd,
                environment: [:],
                apiBaseURL: "http://127.0.0.1:\(port)/v1",
                modelIdentifier: mlxRepo,
                safeContextLength: safeCtx
            )
        }

        if let ollamaTag = model.ollamaTag {
            var env: [String: String] = [
                "OLLAMA_NUM_CTX": "\(safeCtx)",
                "OLLAMA_FLASH_ATTENTION": "1"
            ]
            if kvFlag != .fp16 {
                env["OLLAMA_KV_CACHE_TYPE"] = kvFlag.llamaCppFlagValue
            }
            let envPrefix = env
                .sorted(by: { $0.key < $1.key })
                .map { "\($0.key)=\($0.value)" }
                .joined(separator: " ")
            let bin = runtimes.ollamaPath ?? "ollama"
            return SafeLaunchPlan(
                engine: .ollama,
                shellCommand: "\(envPrefix) \(bin) run \(ollamaTag)",
                environment: env,
                apiBaseURL: "http://127.0.0.1:11434/v1",
                modelIdentifier: ollamaTag,
                safeContextLength: safeCtx
            )
        }

        let gguf = model.ggufRepo ?? model.mlxRepo ?? model.id
        let bin = runtimes.llamaServerPath ?? "llama-server"
        let cmd = "\(bin) -hf \(gguf) -c \(safeCtx) -ctk \(kvFlag.llamaCppFlagValue) -ctv \(kvFlag.llamaCppFlagValue) -ngl 99 --port \(port)"
        return SafeLaunchPlan(
            engine: .llamaCpp,
            shellCommand: cmd,
            environment: [:],
            apiBaseURL: "http://127.0.0.1:\(port)/v1",
            modelIdentifier: gguf,
            safeContextLength: safeCtx
        )
    }

    public func listInstalledOllamaTags(ollamaPath: String? = nil) -> Set<String> {
        let bin = ollamaPath ?? detectRuntimes().ollamaPath
        guard let bin else { return [] }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: bin)
        process.arguments = ["list"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let output = String(data: data, encoding: .utf8) else { return [] }
            let lines = output.split(separator: "\n").dropFirst()
            var tags = Set<String>()
            for line in lines {
                if let firstCol = line.split(whereSeparator: { $0.isWhitespace }).first {
                    tags.insert(String(firstCol))
                }
            }
            return tags
        } catch {
            return []
        }
    }

    public func isModelInstalled(_ model: LLMModelSpec, ollamaTags: Set<String>) -> Bool {
        if let tag = model.ollamaTag {
            if ollamaTags.contains(tag) || ollamaTags.contains("\(tag):latest") {
                return true
            }
        }
        if let mlxRepo = model.mlxRepo {
            let hfFolder = "models--" + mlxRepo.replacingOccurrences(of: "/", with: "--")
            let hubPath = (NSHomeDirectory() as NSString)
                .appendingPathComponent(".cache/huggingface/hub/\(hfFolder)")
            if FileManager.default.fileExists(atPath: hubPath) {
                return true
            }
        }
        return false
    }

    public static func extractProgressPercent(from logLine: String) -> Double? {
        guard let regex = try? NSRegularExpression(pattern: #"(\d{1,3})%"#) else { return nil }
        let range = NSRange(logLine.startIndex..<logLine.endIndex, in: logLine)
        let matches = regex.matches(in: logLine, options: [], range: range)
        guard let last = matches.last,
              last.numberOfRanges >= 2,
              let numRange = Range(last.range(at: 1), in: logLine),
              let pct = Double(logLine[numRange]),
              pct >= 0, pct <= 100 else {
            return nil
        }
        return pct / 100.0
    }

    private func findExecutable(named name: String, extraDirs: [String]) -> String? {
        let envPaths = (ProcessInfo.processInfo.environment["PATH"] ?? "")
            .split(separator: ":")
            .map(String.init)
        for dir in extraDirs + envPaths {
            let candidate = (dir as NSString).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }
}

public struct OllamaDaemonClient: Sendable {
    private struct PullChunk: Decodable {
        let status: String?
        let total: Int64?
        let completed: Int64?
        let error: String?
    }

    public init() {}

    public func isDaemonReachable(host: String = "http://127.0.0.1:11434") async -> Bool {
        guard let url = URL(string: "\(host)/api/tags") else { return false }
        var req = URLRequest(url: url)
        req.timeoutInterval = 1.5
        do {
            let (_, resp) = try await URLSession.shared.data(for: req)
            return (resp as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    public func pullModel(
        modelTag: String,
        host: String = "http://127.0.0.1:11434",
        onProgress: @Sendable (PullProgress) -> Void
    ) async throws {
        guard let url = URL(string: "\(host)/api/pull") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 3600
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "name": modelTag,
            "stream": true
        ])

        let (bytes, response) = try await URLSession.shared.bytes(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(
                domain: "OllamaDaemonClient",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Ollama pull failed with HTTP \(http.statusCode)"]
            )
        }

        let decoder = JSONDecoder()
        for try await line in bytes.lines {
            guard let data = line.data(using: .utf8),
                  let chunk = try? decoder.decode(PullChunk.self, from: data) else {
                continue
            }
            if let errorMsg = chunk.error, !errorMsg.isEmpty {
                throw NSError(
                    domain: "OllamaDaemonClient",
                    code: -2,
                    userInfo: [NSLocalizedDescriptionKey: errorMsg]
                )
            }
            let total = chunk.total ?? 0
            let completed = chunk.completed ?? 0
            let fraction: Double? = total > 0 ? min(1.0, max(0.0, Double(completed) / Double(total))) : nil
            let statusText = chunk.status ?? "Downloading"
            onProgress(PullProgress(
                status: statusText,
                fractionCompleted: fraction,
                completedBytes: completed,
                totalBytes: total
            ))
        }
    }
}

public struct LocalChatClient: Sendable {
    public init() {}

    public func sendPrompt(
        engine: LaunchEngine,
        baseURL: String,
        model: String,
        prompt: String,
        numCtx: Int
    ) async throws -> String {
        if engine == .ollama {
            let rootURL = baseURL.replacingOccurrences(of: "/v1", with: "")
            guard let url = URL(string: "\(rootURL)/api/chat") else {
                throw URLError(.badURL)
            }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.timeoutInterval = 120

            let payload: [String: Any] = [
                "model": model,
                "messages": [["role": "user", "content": prompt]],
                "stream": false,
                "options": ["num_ctx": numCtx]
            ]
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)

            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                let raw = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
                throw NSError(domain: "LocalChatClient", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: raw])
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let message = json["message"] as? [String: Any],
                  let content = message["content"] as? String else {
                throw NSError(domain: "LocalChatClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unexpected Ollama response"])
            }
            return content
        }

        guard let url = URL(string: "\(baseURL)/chat/completions") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120

        let payload: [String: Any] = [
            "model": model,
            "messages": [["role": "user", "content": prompt]],
            "stream": false
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            let raw = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw NSError(domain: "LocalChatClient", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: raw])
        }

        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw NSError(domain: "LocalChatClient", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unexpected API response"])
        }
        return content
    }
}
