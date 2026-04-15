import Foundation

public enum ProjectCatalog {
    public static let defaultNames = [
        "iot",
        "jellyfin",
        "arr-project",
        "watchtower"
    ]

    public static func merge(projects: [DockerProject], preferredNames: [String]) -> [DockerProject] {
        let names = normalizedNames(from: preferredNames)
        var existingByName: [String: DockerProject] = [:]

        for project in projects {
            let key = normalizedLookupKey(for: project.name)
            guard !key.isEmpty, existingByName[key] == nil else {
                continue
            }
            existingByName[key] = project
        }

        let mergedPreferred = names.map { projectName -> DockerProject in
            let lookupKey = normalizedLookupKey(for: projectName)

            if let existing = existingByName.removeValue(forKey: lookupKey) {
                return existing
            }

            return DockerProject(
                id: "missing-\(projectName)",
                name: projectName,
                status: .missing,
                lastOperationSummary: "Project not returned by DSM."
            )
        }

        let extras = existingByName.values
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        return mergedPreferred + extras
    }

    public static func normalizedNames(from names: [String]) -> [String] {
        var deduplicatedNames: [String] = []
        var seen: Set<String> = []

        for name in names {
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            let lookupKey = normalizedLookupKey(for: trimmedName)

            guard !lookupKey.isEmpty, seen.insert(lookupKey).inserted else {
                continue
            }

            deduplicatedNames.append(trimmedName)
        }

        return deduplicatedNames
    }

    private static func normalizedLookupKey(for name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}
