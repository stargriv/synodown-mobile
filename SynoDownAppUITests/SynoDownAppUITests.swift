import XCTest

final class SynoDownAppUITests: XCTestCase {
    private func launchApp(environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append("UITEST_MODE")
        app.launchEnvironment.merge(environment) { _, new in new }
        app.launch()
        return app
    }

    func testShutdownConfirmationFlow() {
        let app = launchApp()

        app.buttons["shutdown.button"].tap()
        XCTAssertTrue(app.buttons["Shutdown NAS"].waitForExistence(timeout: 1))
        app.buttons["Shutdown NAS"].tap()
        XCTAssertTrue(app.staticTexts["Shutdown initiated successfully."].waitForExistence(timeout: 2))
        XCTAssertEqual(app.staticTexts["operation.status"].label, "Shutdown initiated successfully.")
    }

    func testProjectActionFlowUpdatesStatus() {
        let app = launchApp()

        let actionButton = app.buttons["project.jellyfin.actionButton"]
        XCTAssertTrue(actionButton.waitForExistence(timeout: 1))
        XCTAssertEqual(actionButton.label, "Start")

        actionButton.tap()

        XCTAssertTrue(app.staticTexts["project.jellyfin.status"].waitForExistence(timeout: 2))
        XCTAssertEqual(app.staticTexts["project.jellyfin.status"].label, "Running")
        XCTAssertEqual(actionButton.label, "Stop")
        XCTAssertTrue(app.staticTexts["jellyfin updated."].waitForExistence(timeout: 2))
    }

    func testBulkStartPartialFailureShowsSummaryAndSuccessfulUpdates() {
        let app = launchApp(
            environment: [
                "UITEST_FAIL_ACTION": "start",
                "UITEST_FAIL_PROJECTS": "watchtower"
            ]
        )

        let startAllButton = app.buttons["projects.startAllButton"]
        XCTAssertTrue(startAllButton.waitForExistence(timeout: 1))
        startAllButton.tap()

        let confirmButton = app.buttons["Start all projects"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 1))
        confirmButton.tap()

        let expectedSummary = "Started 3 of 4 projects. Failure: watchtower: Mock start failure for watchtower."
        let feedbackBanner = app.staticTexts["feedback.banner"]

        XCTAssertTrue(feedbackBanner.waitForExistence(timeout: 2))
        XCTAssertEqual(feedbackBanner.label, expectedSummary)
        XCTAssertEqual(app.staticTexts["operation.status"].label, expectedSummary)
        XCTAssertEqual(app.staticTexts["project.jellyfin.status"].label, "Running")
        XCTAssertEqual(app.staticTexts["project.watchtower.status"].label, "Stopped")
    }

    func testBulkStartSuccessShowsSummaryAndUpdatesAllProjects() {
        let app = launchApp()

        let startAllButton = app.buttons["projects.startAllButton"]
        XCTAssertTrue(startAllButton.waitForExistence(timeout: 1))
        startAllButton.tap()

        let confirmButton = app.buttons["Start all projects"]
        XCTAssertTrue(confirmButton.waitForExistence(timeout: 1))
        confirmButton.tap()

        let expectedSummary = "Started 4 projects."
        let operationStatus = app.staticTexts["operation.status"]

        let summaryExpectation = NSPredicate(format: "label == %@", expectedSummary)
        expectation(for: summaryExpectation, evaluatedWith: operationStatus)
        waitForExpectations(timeout: 2)

        XCTAssertFalse(app.staticTexts["feedback.banner"].exists)
        XCTAssertEqual(operationStatus.label, expectedSummary)
        XCTAssertEqual(app.staticTexts["project.jellyfin.status"].label, "Running")
        XCTAssertEqual(app.staticTexts["project.watchtower.status"].label, "Running")
    }
}
