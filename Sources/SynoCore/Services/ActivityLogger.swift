import Foundation

public actor ActivityLogger {
    private var entries: [ActivityLogEntry] = []

    public init() {}

    public func append(_ entry: ActivityLogEntry) {
        entries.append(entry)
    }

    public func snapshot() -> [ActivityLogEntry] {
        entries.sorted { $0.timestamp > $1.timestamp }
    }

    public func clear() {
        entries.removeAll()
    }
}
