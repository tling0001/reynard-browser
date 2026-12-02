import Foundation

struct SavedWebApp: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String
    var urlString: String
    var iconData: Data?
    var launchesAsApp: Bool
    let createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        urlString: String,
        iconData: Data? = nil,
        launchesAsApp: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.urlString = urlString
        self.iconData = iconData
        self.launchesAsApp = launchesAsApp
        self.createdAt = createdAt
    }
}

final class SavedWebAppStore {
    static let shared = SavedWebAppStore()
    private let defaultsKey = "com.minh-ton.Reynard.savedWebApps"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var apps: [SavedWebApp] {
        guard let data = defaults.data(forKey: defaultsKey),
              let apps = try? JSONDecoder().decode([SavedWebApp].self, from: data) else {
            return []
        }
        return apps.sorted { $0.createdAt < $1.createdAt }
    }

    func app(withID id: UUID) -> SavedWebApp? {
        apps.first { $0.id == id }
    }

    func save(_ app: SavedWebApp) {
        var current = apps
        if let index = current.firstIndex(where: { $0.id == app.id }) {
            current[index] = app
        } else {
            current.append(app)
        }
        persist(current)
    }

    func remove(_ app: SavedWebApp) {
        persist(apps.filter { $0.id != app.id })
    }

    private func persist(_ apps: [SavedWebApp]) {
        guard let data = try? JSONEncoder().encode(apps) else { return }
        defaults.set(data, forKey: defaultsKey)
    }
}
