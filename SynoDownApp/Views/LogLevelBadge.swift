import SwiftUI
import SynoCore

struct LogLevelBadge: View {
    let level: ActivityLogEntry.Level

    var body: some View {
        Text(level.displayName)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(level.tint.opacity(0.18), in: Capsule())
            .foregroundStyle(level.tint)
            .accessibilityLabel("Log level: \(level.displayName)")
    }
}

private extension ActivityLogEntry.Level {
    var displayName: String {
        switch self {
        case .info:
            "Info"
        case .success:
            "Success"
        case .warning:
            "Warning"
        case .error:
            "Error"
        }
    }

    var tint: Color {
        switch self {
        case .info:
            .blue
        case .success:
            .green
        case .warning:
            .orange
        case .error:
            .red
        }
    }
}
