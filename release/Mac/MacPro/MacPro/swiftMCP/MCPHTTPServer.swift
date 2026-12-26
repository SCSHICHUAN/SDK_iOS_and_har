import Foundation
import Network

/// Minimal, local-only MCP Streamable HTTP endpoint used by MacPro.
/// It implements the MCP initialize, tools/list and tools/call requests and
/// deliberately keeps all scene work in MCPSceneProvider.
final class MCPHTTPServer {
    private let port: NWEndpoint.Port
    private let provider: MCPSceneProvider
    private var listener: NWListener?
    private let queue = DispatchQueue(label: "com.macpro.mcp.server")

    init(port: UInt16 = 17890, provider: MCPSceneProvider) {
        self.port = NWEndpoint.Port(rawValue: port)!
        self.provider = provider
    }

    var isRunning: Bool { listener != nil }

    func start() throws {
        guard listener == nil else { return }
        let listener = try NWListener(using: .tcp, on: port)
        listener.newConnectionHandler = { [weak self] connection in
            self?.accept(connection)
        }
        listener.stateUpdateHandler = { (state: NWListener.State) in
            if case .failed(let error) = state {
                fputs("[MacPro MCP] listener failed: \(error)\n", stderr)
            }
        }
        self.listener = listener
        listener.start(queue: queue)
        fputs("[MacPro MCP] listening on http://127.0.0.1:\(port.rawValue)/mcp\n", stderr)
    }

    func stop() {
        listener?.cancel()
        listener = nil
    }

    private func accept(_ connection: NWConnection) {
        if case let .hostPort(host, _) = connection.endpoint {
            let address = host.debugDescription
            guard address == "127.0.0.1" || address == "::1" else {
                connection.cancel()
                return
            }
        }
        connection.start(queue: queue)
        receive(on: connection, buffer: Data())
    }

    private struct HTTPRequest {
        let method: String
        let path: String
        let body: Data
        let keepAlive: Bool
    }

    private func receive(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self, weak connection] data, _, isComplete, error in
            guard let self, let connection else { return }
            var next = buffer
            if let data { next.append(data) }

            if let request = self.parseRequest(next) {
                self.handle(request: request, on: connection)
                return
            }
            if isComplete || error != nil { connection.cancel(); return }
            self.receive(on: connection, buffer: next)
        }
    }

    private func parseRequest(_ data: Data) -> HTTPRequest? {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else { return nil }
        let header = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self)
        let lines = header.split(separator: "\r\n")
        guard let first = lines.first else { return nil }
        let requestLine = first.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard requestLine.count >= 2 else { return nil }
        let method = requestLine[0]
        let path = requestLine[1]
        guard method == "POST" || method == "GET" || method == "HEAD" else { return nil }
        var length = 0
        var keepAlive = true
        for line in lines.dropFirst() {
            let pair = line.split(separator: ":", maxSplits: 1).map(String.init)
            guard pair.count == 2 else { continue }
            if pair[0].lowercased() == "content-length" { length = Int(pair[1].trimmingCharacters(in: .whitespaces)) ?? 0 }
            if pair[0].lowercased() == "connection" && pair[1].lowercased().contains("close") { keepAlive = false }
        }
        let bodyStart = headerEnd.upperBound
        guard data.count >= bodyStart + length else { return nil }
        return HTTPRequest(method: method, path: path, body: Data(data[bodyStart..<(bodyStart + length)]), keepAlive: keepAlive)
    }

    private func handle(request: HTTPRequest, on connection: NWConnection) {
        if request.method == "GET" || request.method == "HEAD" {
            let body = Data("MacPro MCP Server is running.\nEndpoint: POST http://127.0.0.1:17890/mcp\nUse MCP initialize/tools/list/tools/call JSON-RPC requests.\n".utf8)
            let payload = request.method == "HEAD" ? Data() : body
            let header = "HTTP/1.1 200 OK\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
            connection.send(content: Data(header.utf8) + payload, completion: .contentProcessed { _ in connection.cancel() })
            return
        }
        let response: Data
        if let object = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] {
            response = encode(jsonRPC(object))
        } else {
            response = encode(error: nil, code: -32700, message: "Invalid JSON")
        }
        let close = request.keepAlive ? "keep-alive" : "close"
        let header = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: \(response.count)\r\nConnection: \(close)\r\n\r\n"
        connection.send(content: Data(header.utf8) + response, completion: .contentProcessed { error in
            if !request.keepAlive || error != nil { connection.cancel() }
            else { self.receive(on: connection, buffer: Data()) }
        })
    }

    private func jsonRPC(_ request: [String: Any]) -> [String: Any] {
        let id = request["id"]
        let method = request["method"] as? String ?? ""
        switch method {
        case "initialize":
            return ["jsonrpc": "2.0", "id": id as Any, "result": [
                "protocolVersion": "2025-06-18",
                "capabilities": ["tools": [:], "prompts": [:]],
                "serverInfo": ["name": "MacPro", "version": "0.1.0"],
                "instructions": agentInstructions()
            ]]
        case "notifications/initialized":
            return ["jsonrpc": "2.0", "id": id as Any, "result": [:]]
        case "tools/list":
            return ["jsonrpc": "2.0", "id": id as Any, "result": ["tools": tools()]]
        case "prompts/list":
            return ["jsonrpc": "2.0", "id": id as Any, "result": ["prompts": prompts()]]
        case "prompts/get":
            let params = request["params"] as? [String: Any] ?? [:]
            guard params["name"] as? String == "inspect_and_annotate_model" else {
                return error(id: id, code: -32602, message: "Unknown prompt")
            }
            return ["jsonrpc": "2.0", "id": id as Any, "result": [
                "description": "查看模型、识别网格并保存配件标注",
                "messages": [["role": "user", "content": ["type": "text", "text": agentInstructions()]]]
            ]]
        case "tools/call":
            return callTool(id: id, params: request["params"] as? [String: Any] ?? [:])
        default:
            return error(id: id, code: -32601, message: "Method not found: \(method)")
        }
    }

    private func callTool(id: Any?, params: [String: Any]) -> [String: Any] {
        let name = params["name"] as? String ?? ""
        let arguments = params["arguments"] as? [String: Any] ?? [:]
        switch name {
        case "fill_mesh_annotation":
            guard let meshID = arguments["mesh_id"] as? Int else { return error(id: id, code: -32602, message: "fill_mesh_annotation requires mesh_id") }
            return providerResult(id: id, result: provider.fillAnnotation(meshID, arguments["part_id"] as? String ?? "", arguments["part_name"] as? String ?? ""))
        case "save_mesh_annotation":
            guard let meshID = arguments["mesh_id"] as? Int else { return error(id: id, code: -32602, message: "save_mesh_annotation requires mesh_id") }
            return providerResult(id: id, result: provider.saveAnnotation(meshID))
        case "get_models": return toolResult(id: id, value: provider.models())
        case "get_current_model": return toolResult(id: id, value: provider.currentModel())
        case "get_model_preview": return providerResult(id: id, result: provider.preview(nil))
        case "get_mesh_preview":
            guard let meshID = arguments["mesh_id"] as? Int else { return error(id: id, code: -32602, message: "get_mesh_preview requires mesh_id") }
            return providerResult(id: id, result: provider.preview(meshID))
        case "get_mesh_geometry":
            guard let meshID = arguments["mesh_id"] as? Int else { return error(id: id, code: -32602, message: "get_mesh_geometry requires mesh_id") }
            return providerResult(id: id, result: provider.geometry(meshID, arguments["detail"] as? String ?? "summary", arguments["max_vertices"] as? Int ?? 2000))
        case "rotate_model": return providerResult(id: id, result: provider.rotate(Float(arguments["dx"] as? Double ?? 0), Float(arguments["dy"] as? Double ?? 0)))
        case "zoom_model": return providerResult(id: id, result: provider.zoom(Float(arguments["amount"] as? Double ?? 0)))
        case "pan_model": return providerResult(id: id, result: provider.pan(Float(arguments["x"] as? Double ?? 0), Float(arguments["y"] as? Double ?? 0)))
        case "reset_view": return providerResult(id: id, result: provider.resetView())
        case "focus_mesh":
            guard let meshID = arguments["mesh_id"] as? Int else { return error(id: id, code: -32602, message: "focus_mesh requires mesh_id") }
            return providerResult(id: id, result: provider.selectMesh(meshID))
        case "isolate_mesh":
            guard let meshID = arguments["mesh_id"] as? Int else { return error(id: id, code: -32602, message: "isolate_mesh requires mesh_id") }
            return providerResult(id: id, result: provider.isolate(meshID))
        case "show_all_meshes": return providerResult(id: id, result: provider.showAll())
        case "get_scene", "get_meshes":
            let value: Any = name == "get_scene" ? ["meshes": provider.snapshot()] : provider.snapshot()
            return toolResult(id: id, value: value)
        case "rename_mesh":
            guard let meshID = arguments["mesh_id"] as? Int, let name = arguments["name"] as? String, !name.isEmpty else {
                return error(id: id, code: -32602, message: "rename_mesh requires mesh_id and name")
            }
            return providerResult(id: id, result: provider.renameMesh(meshID, name))
        case "select_mesh":
            guard let meshID = arguments["mesh_id"] as? Int else {
                return error(id: id, code: -32602, message: "select_mesh requires mesh_id")
            }
            return providerResult(id: id, result: provider.selectMesh(meshID))
        default:
            return error(id: id, code: -32602, message: "Unknown tool: \(name)")
        }
    }

    private func tools() -> [[String: Any]] {
        [
            ["name": "get_scene", "description": "读取当前 MacPro 模型和网格标注", "inputSchema": ["type": "object", "properties": [:]]],
            ["name": "get_models", "description": "获取已导入模型列表", "inputSchema": ["type": "object", "properties": [:]]],
            ["name": "get_current_model", "description": "获取当前模型信息", "inputSchema": ["type": "object", "properties": [:]]],
            ["name": "get_model_preview", "description": "获取整体模型预览图（base64 PNG）", "inputSchema": ["type": "object", "properties": [:]]],
            ["name": "get_meshes", "description": "获取当前模型的网格列表", "inputSchema": ["type": "object", "properties": [:]]],
            ["name": "get_mesh_preview", "description": "获取网格预览图（base64 PNG）", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"]], "required": ["mesh_id"]]],
            ["name": "get_mesh_geometry", "description": "获取网格摘要、采样或完整几何数据", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"], "detail": ["type": "string"], "max_vertices": ["type": "integer"]], "required": ["mesh_id"]]],
            ["name": "rename_mesh", "description": "修改指定网格的显示名称并保存到当前模型记录", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"], "name": ["type": "string"]], "required": ["mesh_id", "name"]]],
            ["name": "fill_mesh_annotation", "description": "填写配件 ID 和配件名称，不立即保存", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"], "part_id": ["type": "string"], "part_name": ["type": "string"]], "required": ["mesh_id", "part_id", "part_name"]]],
            ["name": "save_mesh_annotation", "description": "保存指定网格的配件标注", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"]], "required": ["mesh_id"]]],
            ["name": "select_mesh", "description": "在 MacPro 视图中选中指定网格", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"]], "required": ["mesh_id"]]],
            ["name": "focus_mesh", "description": "选中并聚焦网格", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"]], "required": ["mesh_id"]]],
            ["name": "isolate_mesh", "description": "只显示指定网格", "inputSchema": ["type": "object", "properties": ["mesh_id": ["type": "integer"]], "required": ["mesh_id"]]],
            ["name": "show_all_meshes", "description": "恢复显示全部网格", "inputSchema": ["type": "object", "properties": [:]]],
            ["name": "rotate_model", "description": "旋转模型视角", "inputSchema": ["type": "object", "properties": ["dx": ["type": "number"], "dy": ["type": "number"]]]],
            ["name": "zoom_model", "description": "放大或缩小模型", "inputSchema": ["type": "object", "properties": ["amount": ["type": "number"]]]],
            ["name": "pan_model", "description": "平移模型视角", "inputSchema": ["type": "object", "properties": ["x": ["type": "number"], "y": ["type": "number"]]]],
            ["name": "reset_view", "description": "恢复默认视角", "inputSchema": ["type": "object", "properties": [:]]]
        ]
    }

    private func prompts() -> [[String: Any]] {
        [[
            "name": "inspect_and_annotate_model",
            "description": "查看整体模型，逐个识别网格，填写配件 ID 和名称并保存",
            "arguments": []
        ]]
    }

    private func agentInstructions() -> String {
        """
        你是 MacPro 3D 模型标注助手。工作流程：
        1. 先调用 get_current_model 或 get_model_preview，判断整体模型是什么，不要立即修改标注。
        2. 用户要求查看网格时，调用 get_meshes、get_mesh_preview；必要时调用 get_mesh_geometry。可用 select_mesh、focus_mesh、isolate_mesh 查看指定网格，完成后用 show_all_meshes 恢复全部模型。
        3. 根据整体模型、网格预览和几何位置判断网格部件。识别失败时调用 rotate_model 做水平旋转（dx=30, dy=0），再获取预览；最多尝试 0、30、60、90 度。仍无法确认时不要猜测。
        4. 确认后调用 rename_mesh 修改网格名称，调用 fill_mesh_annotation 填写配件 ID 和配件名称，最后调用 save_mesh_annotation 保存。
        5. 保存后再次调用 get_meshes 确认结果。每次只处理用户指定的网格；没有明确要求保存时不要保存。
        """
    }

    private func toolResult(id: Any?, value: Any) -> [String: Any] {
        ["jsonrpc": "2.0", "id": id as Any, "result": ["content": [["type": "text", "text": string(value)]]]]
    }

    private func providerResult(id: Any?, result: Result<String, Error>) -> [String: Any] {
        switch result {
        case .success(let value): return toolResult(id: id, value: ["message": value])
        case .failure(let failure): return self.error(id: id, code: -32000, message: failure.localizedDescription)
        }
    }

    private func error(id: Any?, code: Int, message: String) -> [String: Any] {
        ["jsonrpc": "2.0", "id": id as Any, "error": ["code": code, "message": message]]
    }

    private func encode(_ object: [String: Any]) -> Data {
        (try? JSONSerialization.data(withJSONObject: object)) ?? Data("{}".utf8)
    }

    private func encode(error id: Any?, code: Int, message: String) -> Data {
        encode(self.error(id: id, code: code, message: message))
    }

    private func string(_ value: Any) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted]), let text = String(data: data, encoding: .utf8) else { return "{}" }
        return text
    }
}
