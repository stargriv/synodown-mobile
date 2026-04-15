import Testing
@testable import SynoCore

struct BulkProjectActionReportTests {
    @Test
    func successSummaryUsesActionVerb() {
        let report = BulkProjectActionReport(
            action: .start,
            successes: ["iot", "jellyfin"]
        )

        #expect(report.completionMessage == "Started 2 projects.")
        #expect(report.hasFailures == false)
    }

    @Test
    func partialFailureSummaryIncludesCountsAndReasons() {
        let report = BulkProjectActionReport(
            action: .stop,
            successes: ["iot"],
            failures: [
                .init(projectName: "jellyfin", reason: "DSM rejected the stop request."),
                .init(projectName: "watchtower", reason: "Request failed with HTTP 502.")
            ]
        )

        #expect(
            report.completionMessage
                == "Stopped 1 of 3 projects. Failures: jellyfin: DSM rejected the stop request.; watchtower: Request failed with HTTP 502."
        )
        #expect(report.hasFailures == true)
    }

    @Test
    func totalFailureSummaryAvoidsFalseSuccessLanguage() {
        let report = BulkProjectActionReport(
            action: .start,
            failures: [
                .init(projectName: "arr-project", reason: "Timed out while connecting to DSM.")
            ]
        )

        #expect(
            report.completionMessage
                == "Unable to start any projects. Failure: arr-project: Timed out while connecting to DSM."
        )
    }
}
