import UIKit

@MainActor
final class CreateShortcutActivity: UIActivity {
    static let identifier = UIActivity.ActivityType("com.minh-ton.Reynard.CreateShortcutActivity")
    private let url: URL

    init(url: URL) {
        self.url = url
        super.init()
    }

    override class var activityCategory: UIActivity.Category { .action }
    override var activityType: UIActivity.ActivityType? { Self.identifier }
    override var activityTitle: String? { NSLocalizedString("Create Shortcut", comment: "") }
    override var activityImage: UIImage? { UIImage(systemName: "square.on.square") }

    override func canPerform(withActivityItems activityItems: [Any]) -> Bool {
        url.host != nil && (url.scheme == "http" || url.scheme == "https")
    }

    override func perform() {
        activityDidFinish(true)
    }
}
