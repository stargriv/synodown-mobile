import Foundation

public struct SynologyDSMService: NASControlling {
    private static let containerManagerPackageIDs = ["ContainerManager", "Docker"]

    private let transport: any NetworkTransport

    public init(transport: any NetworkTransport) {
        self.transport = transport
    }

    public func testConnection(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        let sid = try await authenticate(using: context, progress: progress)
        try await emit(.completed, "Connection verified.", progress: progress)
        try await logout(sessionID: sid, using: context)
    }

    public func shutdown(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        let sid = try await authenticate(using: context, progress: progress)

        do {
            try await emit(.sendingCommand, "Sending shutdown command via DSM API…", progress: progress)

            guard try await attemptAPIShutdown(sessionID: sid, context: context) else {
                try await logout(sessionID: sid, using: context)
                throw NASServiceError.shutdownFailed
            }

            try await emit(.verifyingResponse, "DSM accepted the shutdown request.", progress: progress)
            try await logout(sessionID: sid, using: context)
            try await emit(.completed, "Shutdown initiated successfully.", progress: progress)
        } catch {
            try? await logout(sessionID: sid, using: context)
            try await emit(.failed, error.localizedDescription, isError: true, progress: progress)
            throw error
        }
    }

    public func fetchProjects(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws -> [DockerProject] {
        let sid = try await authenticate(using: context, progress: progress)

        do {
            try await emit(.loadingProjects, "Loading Docker Compose projects…", progress: progress)
            let projects = try await listProjects(sessionID: sid, context: context)
            try await logout(sessionID: sid, using: context)
            try await emit(.completed, "Project status refreshed.", progress: progress)
            if context.useAutoDiscovery {
                return projects
            }
            return ProjectCatalog.merge(projects: projects, preferredNames: context.normalizedProjectNames)
        } catch {
            try? await logout(sessionID: sid, using: context)
            try await emit(.failed, error.localizedDescription, isError: true, progress: progress)
            throw error
        }
    }

    public func fetchContainerManagerStatus(
        using context: NASConnectionContext
    ) async throws -> Bool {
        let sid = try await authenticate(using: context, progress: nil)

        do {
            let request = try makeGetRequest(
                baseURL: context,
                path: "/webapi/entry.cgi",
                query: [
                    ("api", "SYNO.Core.Package"),
                    ("method", "list"),
                    ("version", "2"),
                    ("additional", #"["status"]"#),
                    ("_sid", sid)
                ]
            )

            let response = try await sendJSON(request)
            try await logout(sessionID: sid, using: context)

            guard (response["success"] as? Bool) == true,
                  let data = response["data"] as? [String: Any],
                  let packages = data["packages"] as? [[String: Any]]
            else { return false }

            for packageID in Self.containerManagerPackageIDs {
                if let pkg = packages.first(where: { ($0["id"] as? String) == packageID }),
                   let additional = pkg["additional"] as? [String: Any],
                   let status = additional["status"] as? String
                {
                    return status.lowercased() == "running"
                }
            }

            return false
        } catch {
            try? await logout(sessionID: sid, using: context)
            throw error
        }
    }

    public func stopContainerManager(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        let sid = try await authenticate(using: context, progress: progress)

        do {
            try await emit(.sendingCommand, "Sending Container Manager stop command via DSM API…", progress: progress)

            guard try await attemptPackageControl(method: "stop", sessionID: sid, context: context) else {
                try await logout(sessionID: sid, using: context)
                throw NASServiceError.containerManagerStopFailed
            }

            try await emit(.verifyingResponse, "DSM accepted the Container Manager stop request.", progress: progress)
            try await logout(sessionID: sid, using: context)
            try await emit(.completed, "Container Manager stop initiated successfully.", progress: progress)
        } catch {
            try? await logout(sessionID: sid, using: context)
            try await emit(.failed, error.localizedDescription, isError: true, progress: progress)
            throw error
        }
    }

    public func startContainerManager(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws {
        let sid = try await authenticate(using: context, progress: progress)

        do {
            try await emit(.sendingCommand, "Sending Container Manager start command via DSM API…", progress: progress)

            guard try await attemptPackageControl(method: "start", sessionID: sid, context: context) else {
                try await logout(sessionID: sid, using: context)
                throw NASServiceError.containerManagerStartFailed
            }

            try await emit(.verifyingResponse, "DSM accepted the Container Manager start request.", progress: progress)
            try await logout(sessionID: sid, using: context)
            try await emit(.completed, "Container Manager started successfully.", progress: progress)
        } catch {
            try? await logout(sessionID: sid, using: context)
            try await emit(.failed, error.localizedDescription, isError: true, progress: progress)
            throw error
        }
    }

    public func performProjectAction(
        _ action: DockerProjectAction,
        projectName: String,
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws -> DockerProject {
        let sid = try await authenticate(using: context, progress: progress)

        do {
            try await emit(.loadingProjects, "Looking up \(projectName)…", progress: progress)
            let projects = try await listProjects(sessionID: sid, context: context)

            guard let project = projects.first(where: { $0.name == projectName }) else {
                try await logout(sessionID: sid, using: context)
                throw NASServiceError.projectNotFound(projectName)
            }

            if project.status == action.desiredStatus {
                try await logout(sessionID: sid, using: context)
                return DockerProject(
                    id: project.id,
                    name: project.name,
                    status: project.status,
                    lastOperationSummary: "\(project.name) is already \(project.status.displayName.lowercased())."
                )
            }

            try await emit(.sendingCommand, "\(action.gerund) \(projectName)…", progress: progress)
            switch action {
            case .start:
                try await startProject(project, sessionID: sid, context: context)
            case .stop:
                try await stopProject(project, sessionID: sid, context: context)
            }

            try await emit(.verifyingResponse, "Refreshing \(projectName) status…", progress: progress)
            let refreshed = try await listProjects(sessionID: sid, context: context)
            try await logout(sessionID: sid, using: context)

            if let updated = refreshed.first(where: { $0.name == projectName }) {
                return DockerProject(
                    id: updated.id,
                    name: updated.name,
                    status: updated.status,
                    lastOperationSummary: "\(projectName) \(action == .start ? "start" : "stop") request completed."
                )
            }

            return DockerProject(
                id: project.id,
                name: project.name,
                status: .missing,
                lastOperationSummary: "\(projectName) disappeared from DSM after the operation."
            )
        } catch {
            try? await logout(sessionID: sid, using: context)
            try await emit(.failed, error.localizedDescription, isError: true, progress: progress)
            throw error
        }
    }

    private func authenticate(
        using context: NASConnectionContext,
        progress: OperationProgressHandler?
    ) async throws -> String {
        try validate(context: context)
        try await emit(.authenticating, "Authenticating with DSM…", progress: progress)

        let request = try makeGetRequest(
            baseURL: context,
            path: "/webapi/auth.cgi",
            query: [
                ("api", "SYNO.API.Auth"),
                ("method", "login"),
                ("version", "3"),
                ("account", context.username),
                ("passwd", context.password),
                ("session", "DSM"),
                ("format", "sid")
            ]
        )

        let response = try await sendJSON(request)
        guard (response["success"] as? Bool) == true,
              let data = response["data"] as? [String: Any],
              let sid = data["sid"] as? String,
              !sid.isEmpty
        else {
            throw NASServiceError.authenticationFailed
        }

        return sid
    }

    private func logout(sessionID: String, using context: NASConnectionContext) async throws {
        let request = try makeGetRequest(
            baseURL: context,
            path: "/webapi/auth.cgi",
            query: [
                ("api", "SYNO.API.Auth"),
                ("method", "logout"),
                ("version", "1"),
                ("_sid", sessionID),
                ("session", "DSM")
            ]
        )

        _ = try? await sendJSON(request)
    }

    private func attemptAPIShutdown(
        sessionID: String,
        context: NASConnectionContext
    ) async throws -> Bool {
        let candidates = [
            ("SYNO.Core.System", "shutdown"),
            ("SYNO.Core.System.Utilization", "shutdown"),
            ("SYNO.DSM.System", "shutdown")
        ]

        for (api, method) in candidates {
            let request = try makeGetRequest(
                baseURL: context,
                path: "/webapi/entry.cgi",
                query: [
                    ("api", api),
                    ("method", method),
                    ("version", "1"),
                    ("_sid", sessionID)
                ]
            )

            let response = try await sendJSON(request)
            if (response["success"] as? Bool) == true {
                return true
            }
        }

        return false
    }

    private func attemptPackageControl(
        method: String,
        sessionID: String,
        context: NASConnectionContext
    ) async throws -> Bool {
        for packageID in Self.containerManagerPackageIDs {
            let request = try makeGetRequest(
                baseURL: context,
                path: "/webapi/entry.cgi",
                query: [
                    ("api", "SYNO.Core.Package.Control"),
                    ("method", method),
                    ("version", "1"),
                    ("id", packageID),
                    ("_sid", sessionID)
                ]
            )

            let response = try await sendJSON(request)
            if (response["success"] as? Bool) == true {
                return true
            }
        }

        return false
    }

    private func listProjects(
        sessionID: String,
        context: NASConnectionContext
    ) async throws -> [DockerProject] {
        let request = try makeGetRequest(
            baseURL: context,
            path: "/webapi/entry.cgi",
            query: [
                ("api", "SYNO.Docker.Project"),
                ("method", "list"),
                ("version", "1"),
                ("_sid", sessionID)
            ]
        )

        let response = try await sendJSON(request)
        guard (response["success"] as? Bool) == true else {
            throw NASServiceError.invalidResponse("DSM did not return Docker project data.")
        }

        let projects = decodeProjects(from: response["data"])

        return projects.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private func decodeProjects(from data: Any?) -> [DockerProject] {
        guard let data else {
            return []
        }

        if let container = data as? [String: Any],
           let rawProjects = container["projects"] as? [Any]
        {
            return rawProjects.compactMap(project(from:))
        }

        if let rawProjects = data as? [Any] {
            return rawProjects.compactMap(project(from:))
        }

        if let keyedProjects = data as? [String: Any] {
            return keyedProjects.values.compactMap(project(from:))
        }

        return []
    }

    private func project(from value: Any) -> DockerProject? {
        guard let raw = value as? [String: Any] else {
            return nil
        }

        let name = (raw["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? (raw["display_name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            ?? ""
        guard !name.isEmpty else {
            return nil
        }

        let identifier = (raw["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedID = identifier.flatMap { $0.isEmpty ? nil : $0 } ?? name

        return DockerProject(
            id: resolvedID,
            name: name,
            status: ProjectStatus(rawStatus: raw["status"] as? String)
        )
    }

    private func startProject(
        _ project: DockerProject,
        sessionID: String,
        context: NASConnectionContext
    ) async throws {
        let streamingRequest = try makePostRequest(
            baseURL: context,
            path: "/webapi/entry.cgi",
            body: [
                "api=SYNO.Docker.Project",
                "method=start_stream",
                "version=1",
                "_sid=\(encodeFormComponent(sessionID))",
                "id=%22\(encodeFormComponent(project.id))%22"
            ].joined(separator: "&")
        )

        _ = try await sendJSON(streamingRequest, allowNonJSON: true)

        let verification = try await listProjects(sessionID: sessionID, context: context)
        if verification.first(where: { $0.name == project.name })?.status == .running {
            return
        }

        let fallbackRequest = try makePostRequest(
            baseURL: context,
            path: "/webapi/entry.cgi",
            body: formBody(
                api: "SYNO.Docker.Project",
                method: "start",
                sessionID: sessionID,
                id: project.id
            )
        )

        let response = try await sendJSON(fallbackRequest)
        guard (response["success"] as? Bool) == true else {
            throw NASServiceError.invalidResponse("DSM rejected the start request for \(project.name).")
        }
    }

    private func stopProject(
        _ project: DockerProject,
        sessionID: String,
        context: NASConnectionContext
    ) async throws {
        let quotedRequest = try makePostRequest(
            baseURL: context,
            path: "/webapi/entry.cgi",
            body: [
                "api=SYNO.Docker.Project",
                "method=stop",
                "version=1",
                "_sid=\(encodeFormComponent(sessionID))",
                "id=%22\(encodeFormComponent(project.id))%22"
            ].joined(separator: "&")
        )

        let quotedResponse = try await sendJSON(quotedRequest)
        if (quotedResponse["success"] as? Bool) == true {
            return
        }

        let fallbackRequest = try makePostRequest(
            baseURL: context,
            path: "/webapi/entry.cgi",
            body: formBody(
                api: "SYNO.Docker.Project",
                method: "stop",
                sessionID: sessionID,
                id: project.id
            )
        )

        let response = try await sendJSON(fallbackRequest)
        guard (response["success"] as? Bool) == true else {
            throw NASServiceError.invalidResponse("DSM rejected the stop request for \(project.name).")
        }
    }

    private func validate(context: NASConnectionContext) throws {
        if context.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw NASServiceError.invalidConfiguration("A NAS host or IP address is required.")
        }

        if context.username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            throw NASServiceError.invalidConfiguration("A DSM username is required.")
        }

        if context.password.isEmpty {
            throw NASServiceError.invalidConfiguration("A DSM password is required.")
        }

        guard context.baseURL != nil else {
            throw NASServiceError.invalidConfiguration("The NAS address could not be parsed.")
        }
    }

    private func makeGetRequest(
        baseURL context: NASConnectionContext,
        path: String,
        query: [(String, String)]
    ) throws -> HTTPRequestData {
        guard let baseURL = context.baseURL else {
            throw NASServiceError.invalidConfiguration("The NAS address could not be parsed.")
        }

        guard var components = URLComponents(url: baseURL.appending(path: path), resolvingAgainstBaseURL: false) else {
            throw NASServiceError.invalidConfiguration("Failed to construct a DSM request URL.")
        }

        components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) }

        guard let url = components.url else {
            throw NASServiceError.invalidConfiguration("Failed to construct a DSM request URL.")
        }

        return HTTPRequestData(
            url: url,
            method: .get,
            timeoutInterval: context.timeoutInterval,
            certificateTrust: context.certificateTrust
        )
    }

    private func makePostRequest(
        baseURL context: NASConnectionContext,
        path: String,
        body: String
    ) throws -> HTTPRequestData {
        guard let baseURL = context.baseURL else {
            throw NASServiceError.invalidConfiguration("The NAS address could not be parsed.")
        }

        let url = baseURL.appending(path: path)
        return HTTPRequestData(
            url: url,
            method: .post,
            headers: ["Content-Type": "application/x-www-form-urlencoded"],
            body: Data(body.utf8),
            timeoutInterval: context.timeoutInterval,
            certificateTrust: context.certificateTrust
        )
    }

    private func formBody(
        api: String,
        method: String,
        sessionID: String,
        id: String
    ) -> String {
        [
            "api=\(encodeFormComponent(api))",
            "method=\(encodeFormComponent(method))",
            "version=1",
            "_sid=\(encodeFormComponent(sessionID))",
            "id=\(encodeFormComponent(id))"
        ].joined(separator: "&")
    }

    private func sendJSON(
        _ request: HTTPRequestData,
        allowNonJSON: Bool = false
    ) async throws -> [String: Any] {
        do {
            let response = try await transport.send(request)
            guard (200 ..< 300).contains(response.statusCode) else {
                throw NASServiceError.httpFailure(response.statusCode)
            }

            if response.data.isEmpty {
                return [:]
            }

            do {
                return try JSONObject.decode(response.data)
            } catch {
                if allowNonJSON {
                    return [:]
                }
                throw error
            }
        } catch let error as NASServiceError {
            throw error
        } catch {
            throw NASServiceError.networkFailure(error.localizedDescription)
        }
    }

    private func emit(
        _ phase: OperationPhase,
        _ message: String,
        isError: Bool = false,
        progress: OperationProgressHandler?
    ) async throws {
        try Task.checkCancellation()
        await progress?(OperationUpdate(phase: phase, message: message, isError: isError))
    }

    private func encodeFormComponent(_ value: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._* ")
        return value
            .addingPercentEncoding(withAllowedCharacters: allowed)?
            .replacingOccurrences(of: " ", with: "+") ?? value
    }
}
