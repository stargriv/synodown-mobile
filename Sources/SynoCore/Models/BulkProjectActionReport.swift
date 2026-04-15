import Foundation

public struct BulkProjectActionReport: Equatable, Sendable {
    public struct Failure: Equatable, Sendable {
        public var projectName: String
        public var reason: String

        public init(projectName: String, reason: String) {
            self.projectName = projectName
            self.reason = reason
        }
    }

    public var action: DockerProjectAction
    public var successes: [String]
    public var failures: [Failure]

    public init(
        action: DockerProjectAction,
        successes: [String] = [],
        failures: [Failure] = []
    ) {
        self.action = action
        self.successes = successes
        self.failures = failures
    }

    public var attemptedCount: Int {
        successes.count + failures.count
    }

    public var hasFailures: Bool {
        !failures.isEmpty
    }

    public var completionMessage: String {
        let verb = action == .start ? "Started" : "Stopped"

        switch (successes.count, failures.count) {
        case let (count, 0):
            return "\(verb) \(count) \(count == 1 ? "project" : "projects")."
        case (0, _):
            return "Unable to \(action.rawValue) any projects. \(failureDetails)"
        default:
            return "\(verb) \(successes.count) of \(attemptedCount) projects. \(failureDetails)"
        }
    }

    private var failureDetails: String {
        let joinedFailures = failures.map { "\($0.projectName): \($0.reason)" }.joined(separator: "; ")
        return failures.count == 1 ? "Failure: \(joinedFailures)" : "Failures: \(joinedFailures)"
    }
}
