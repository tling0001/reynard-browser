import AppIntents
import Foundation

@available(iOS 16.0, *)
struct SavedWebAppEntity: AppEntity, Identifiable {
    let id: String
    let title: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Web App"
    static var defaultQuery = SavedWebAppEntityQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    init(_ app: SavedWebApp) {
        id = app.id.uuidString
        title = app.title
    }
}

@available(iOS 16.0, *)
struct SavedWebAppEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [SavedWebAppEntity] {
        await MainActor.run {
            let requestedIDs = Set(identifiers)
            return SavedWebAppStore.shared.apps
                .filter { requestedIDs.contains($0.id.uuidString) }
                .map(SavedWebAppEntity.init)
        }
    }

    func suggestedEntities() async throws -> [SavedWebAppEntity] {
        await MainActor.run {
            SavedWebAppStore.shared.apps.map(SavedWebAppEntity.init)
        }
    }
}

@available(iOS 16.0, *)
struct OpenSavedWebAppIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Web App"
    static var description = IntentDescription("Opens a saved website in its own app-style browser window.")
    static var openAppWhenRun = true

    @Parameter(title: "App")
    var app: SavedWebAppEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Open \(\.$app)")
    }

    func perform() async throws -> some IntentResult {
        let savedApp: SavedWebApp? = await MainActor.run { () -> SavedWebApp? in
            guard let id = UUID(uuidString: app.id) else { return nil }
            return SavedWebAppStore.shared.app(withID: id)
        }
        guard let savedApp else {
            throw OpenSavedWebAppIntentError.appNoLongerAvailable
        }

        await MainActor.run {
            BrowserWindowManager.shared.openWebApp(savedApp, forceStandalone: true)
        }
        return .result()
    }
}

@available(iOS 16.0, *)
private enum OpenSavedWebAppIntentError: LocalizedError {
    case appNoLongerAvailable

    var errorDescription: String? {
        "This saved web app is no longer available. Open Reynard and save it again."
    }
}

@available(iOS 16.0, *)
struct ReynardAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenSavedWebAppIntent(),
            phrases: ["Open \(\.$app) in \(.applicationName)"],
            shortTitle: "Open Web App",
            systemImageName: "globe"
        )
    }
}
