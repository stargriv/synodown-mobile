import Foundation
import Testing
@testable import SynoCore

struct SynologyDSMServiceTests {
    private let context = NASConnectionContext(
        host: "nas.local",
        port: 5000,
        useHTTPS: true,
        username: "admin",
        password: "secret",
        useSSHFallback: true,
        sshPort: 22,
        certificateTrust: .system,
        projectNames: ["iot", "jellyfin"]
    )

    @Test
    func testConnectionAuthenticatesAndLogsOut() async throws {
        let transport = MockTransport { request in
            if request.url.path == "/webapi/auth.cgi", request.url.query?.contains("method=login") == true {
                return .init(statusCode: 200, data: Data(#"{"success":true,"data":{"sid":"abc123"}}"#.utf8))
            }

            return .init(statusCode: 200, data: Data(#"{"success":true}"#.utf8))
        }

        let service = SynologyDSMService(transport: transport)
        try await service.testConnection(using: context, progress: nil)

        let requests = await transport.snapshot()
        #expect(requests.count == 2)
        #expect(requests[0].url.query?.contains("method=login") == true)
        #expect(requests[1].url.query?.contains("method=logout") == true)
    }

    @Test
    func testShutdownFallsBackToSSHWhenDSMEndpointsFail() async throws {
        let ssh = MockSSHExecutor()
        let transport = MockTransport { request in
            if request.url.path == "/webapi/auth.cgi", request.url.query?.contains("method=login") == true {
                return .init(statusCode: 200, data: Data(#"{"success":true,"data":{"sid":"abc123"}}"#.utf8))
            }

            if request.url.path == "/webapi/entry.cgi" {
                return .init(statusCode: 200, data: Data(#"{"success":false}"#.utf8))
            }

            return .init(statusCode: 200, data: Data(#"{"success":true}"#.utf8))
        }

        let service = SynologyDSMService(transport: transport, sshExecutor: ssh)
        try await service.shutdown(using: context, progress: nil)

        let requests = await transport.snapshot()
        #expect(requests.filter { $0.url.path == "/webapi/entry.cgi" }.count == 3)
        #expect(await ssh.invocations == 1)
    }

    @Test
    func testFetchProjectsAddsMissingPreferredProjects() async throws {
        let transport = MockTransport { request in
            if request.url.path == "/webapi/auth.cgi", request.url.query?.contains("method=login") == true {
                return .init(statusCode: 200, data: Data(#"{"success":true,"data":{"sid":"abc123"}}"#.utf8))
            }

            if request.url.path == "/webapi/entry.cgi" {
                return .init(statusCode: 200, data: Data(#"{"success":true,"data":{"1":{"id":"1","name":"iot","status":"RUNNING"}}}"#.utf8))
            }

            return .init(statusCode: 200, data: Data(#"{"success":true}"#.utf8))
        }

        let service = SynologyDSMService(transport: transport)
        let projects = try await service.fetchProjects(using: context, progress: nil)

        #expect(projects.map(\.name) == ["iot", "jellyfin"])
        #expect(projects[0].status == .running)
        #expect(projects[1].status == .missing)
    }

    @Test
    func testFetchProjectsSupportsArrayResponseShape() async throws {
        let transport = MockTransport { request in
            if request.url.path == "/webapi/auth.cgi", request.url.query?.contains("method=login") == true {
                return .init(statusCode: 200, data: Data(#"{"success":true,"data":{"sid":"abc123"}}"#.utf8))
            }

            if request.url.path == "/webapi/entry.cgi" {
                return .init(
                    statusCode: 200,
                    data: Data(
                        #"{"success":true,"data":{"total":2,"projects":[{"id":"project-1","name":"iot","status":"running"},{"id":"project-2","name":"jellyfin","display_name":"Jellyfin","status":"STOPPED"}]}}"#.utf8
                    )
                )
            }

            return .init(statusCode: 200, data: Data(#"{"success":true}"#.utf8))
        }

        let service = SynologyDSMService(transport: transport)
        let projects = try await service.fetchProjects(using: context, progress: nil)

        #expect(projects.map(\.id) == ["project-1", "project-2"])
        #expect(projects.map(\.name) == ["iot", "jellyfin"])
        #expect(projects.map(\.status) == [.running, .stopped])
    }

    @Test
    func testStartProjectUsesQuotedStreamingRequestBeforeFallback() async throws {
        let transport = MockTransport { request in
            if request.url.path == "/webapi/auth.cgi", request.url.query?.contains("method=login") == true {
                return .init(statusCode: 200, data: Data(#"{"success":true,"data":{"sid":"abc123"}}"#.utf8))
            }

            if request.url.path == "/webapi/entry.cgi",
               request.method == .get,
               request.url.query?.contains("method=list") == true
            {
                return .init(statusCode: 200, data: Data(#"{"success":true,"data":{"1":{"id":"project-1","name":"iot","status":"STOPPED"}}}"#.utf8))
            }

            if request.url.path == "/webapi/entry.cgi", request.method == .post {
                let body = request.body.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                if body.contains("method=start_stream") {
                    return .init(statusCode: 200, data: Data("stream output".utf8))
                }
                return .init(statusCode: 200, data: Data(#"{"success":true}"#.utf8))
            }

            return .init(statusCode: 200, data: Data(#"{"success":true}"#.utf8))
        }

        let service = SynologyDSMService(transport: transport)
        _ = try await service.performProjectAction(.start, projectName: "iot", using: context, progress: nil)

        let requests = await transport.snapshot()
        let postBodies = requests.compactMap { $0.body.flatMap { String(data: $0, encoding: .utf8) } }
        #expect(postBodies.contains(where: { $0.contains("method=start_stream") && $0.contains("id=%22project-1%22") }))
    }
}
