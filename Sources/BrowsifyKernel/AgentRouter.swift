import Foundation

public enum AgentMethod: String, CaseIterable, Sendable {
    case sessionCreate = "session.create"
    case sessionClose = "session.close"
    case sessionTrace = "session.trace"
    case policyGet = "policy.get"
    case policySet = "policy.set"
    case tabsList = "tabs.list"
    case tabCreate = "tab.create"
    case tabClose = "tab.close"
    case tabActivate = "tab.activate"
    case pageNavigate = "page.navigate"
    case pageReload = "page.reload"
    case pageBack = "page.back"
    case pageForward = "page.forward"
    case pageSnapshot = "page.snapshot"
    case pageAct = "page.act"
}

public enum AgentCommand: Equatable, Sendable {
    case sessionCreate(policy: AgentPolicy?)
    case sessionClose
    case sessionTrace
    case policyGet
    case policySet(AgentPolicy)
    case tabsList
    case tabCreate(url: String?, activate: Bool)
    case tabClose(id: String?)
    case tabActivate(id: String)
    case pageNavigate(url: String, tabId: String?)
    case pageReload(tabId: String?)
    case pageBack(tabId: String?)
    case pageForward(tabId: String?)
    case pageSnapshot(tabId: String?)
    case pageAct(action: PageAction, tabId: String?)
}

public enum AgentRouter {
    public static func decode(_ line: String) throws -> JSONRPCRequest {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AgentRouterError.emptyLine
        }
        return try JSONDecoder.browsify.decode(JSONRPCRequest.self, from: Data(trimmed.utf8))
    }

    public static func command(from request: JSONRPCRequest) -> Result<AgentCommand, JSONRPCError> {
        guard let method = AgentMethod(rawValue: request.method) else {
            return .failure(.methodNotFound(request.method))
        }
        let params = request.params

        switch method {
        case .sessionCreate:
            let policy = params.flatMap { try? decodePolicy($0) }
            return .success(.sessionCreate(policy: policy))
        case .sessionClose:
            return .success(.sessionClose)
        case .sessionTrace:
            return .success(.sessionTrace)
        case .policyGet:
            return .success(.policyGet)
        case .policySet:
            guard let params, let policy = try? decodePolicy(params) else {
                return .failure(.invalidParams("policy.set requires a policy object"))
            }
            return .success(.policySet(policy))
        case .tabsList:
            return .success(.tabsList)
        case .tabCreate:
            return .success(.tabCreate(url: params?["url"]?.string, activate: params?["activate"]?.bool ?? true))
        case .tabClose:
            return .success(.tabClose(id: params?["tabId"]?.string ?? params?["id"]?.string))
        case .tabActivate:
            guard let id = params?["tabId"]?.string ?? params?["id"]?.string else {
                return .failure(.invalidParams("tab.activate requires tabId"))
            }
            return .success(.tabActivate(id: id))
        case .pageNavigate:
            guard let url = params?["url"]?.string, !url.isEmpty else {
                return .failure(.invalidParams("page.navigate requires url"))
            }
            return .success(.pageNavigate(url: url, tabId: params?["tabId"]?.string))
        case .pageReload:
            return .success(.pageReload(tabId: params?["tabId"]?.string))
        case .pageBack:
            return .success(.pageBack(tabId: params?["tabId"]?.string))
        case .pageForward:
            return .success(.pageForward(tabId: params?["tabId"]?.string))
        case .pageSnapshot:
            return .success(.pageSnapshot(tabId: params?["tabId"]?.string))
        case .pageAct:
            guard let params else {
                return .failure(.invalidParams("page.act requires an action"))
            }
            do {
                let action = try decodeAction(params)
                return .success(.pageAct(action: action, tabId: params["tabId"]?.string))
            } catch {
                return .failure(.invalidParams("invalid page.act payload"))
            }
        }
    }

    public static func encode(_ response: JSONRPCResponse) throws -> String {
        let data = try JSONEncoder.browsify.encode(response)
        guard var line = String(data: data, encoding: .utf8) else {
            throw AgentRouterError.encodingFailed
        }
        if !line.hasSuffix("\n") {
            line.append("\n")
        }
        return line
    }

    public static func success<T: Encodable>(id: JSONRPCID?, _ value: T) throws -> JSONRPCResponse {
        JSONRPCResponse(id: id, result: try JSONValue.encode(value))
    }

    public static func failure(id: JSONRPCID?, _ error: JSONRPCError) -> JSONRPCResponse {
        JSONRPCResponse(id: id, error: error)
    }

    private static func decodePolicy(_ value: JSONValue) throws -> AgentPolicy {
        let data = try JSONEncoder.browsify.encode(value)
        return try JSONDecoder.browsify.decode(AgentPolicy.self, from: data)
    }

    private static func decodeAction(_ value: JSONValue) throws -> PageAction {
        let payload = value["action"] ?? value
        let data = try JSONEncoder.browsify.encode(payload)
        return try JSONDecoder.browsify.decode(PageAction.self, from: data)
    }
}

public enum AgentRouterError: Error, Equatable {
    case emptyLine
    case encodingFailed
}
