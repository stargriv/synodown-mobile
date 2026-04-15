import Testing
@testable import SynoCore

struct ProjectCatalogTests {
    @Test
    func testMergeRetainsPreferredOrdering() {
        let merged = ProjectCatalog.merge(
            projects: [
                .init(id: "2", name: "watchtower", status: .running),
                .init(id: "1", name: "jellyfin", status: .stopped)
            ],
            preferredNames: ["jellyfin", "iot"]
        )

        #expect(merged.map(\.name) == ["jellyfin", "iot", "watchtower"])
        #expect(merged[1].status == .missing)
    }

    @Test
    func testMergeDeduplicatesPreferredNamesSafely() {
        let merged = ProjectCatalog.merge(
            projects: [
                .init(id: "1", name: "jellyfin", status: .running),
                .init(id: "2", name: "watchtower", status: .stopped)
            ],
            preferredNames: [" jellyfin ", "watchtower", "JELLYFIN", "", "watchtower "]
        )

        #expect(merged.map(\.name) == ["jellyfin", "watchtower"])
        #expect(merged.map(\.status) == [.running, .stopped])
    }

    @Test
    func testMergeSupportsClearingPreferredProjects() {
        let merged = ProjectCatalog.merge(
            projects: [
                .init(id: "1", name: "jellyfin", status: .running)
            ],
            preferredNames: []
        )

        #expect(merged.map(\.name) == ["jellyfin"])
    }

    @Test
    func testNormalizedNamesPreservesFirstUniqueTrimmedName() {
        #expect(
            ProjectCatalog.normalizedNames(from: [" jellyfin ", "", "JELLYFIN", "watchtower", "watchtower "])
            == ["jellyfin", "watchtower"]
        )
    }
}
