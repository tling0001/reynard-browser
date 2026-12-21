import UIKit

@MainActor
final class AppsViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
    private var apps: [SavedWebApp] = []
    private var collectionView: UICollectionView!

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Apps", comment: "")
        view.backgroundColor = .systemBackground
        navigationItem.largeTitleDisplayMode = .always
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: NSLocalizedString("Back", comment: ""), style: .plain, target: self, action: #selector(close))
        let layout = UICollectionViewFlowLayout()
        layout.minimumInteritemSpacing = 8
        layout.minimumLineSpacing = 22
        layout.sectionInset = UIEdgeInsets(top: 24, left: 16, bottom: 24, right: 16)
        collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        collectionView.backgroundColor = .clear
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(AppsGridCell.self, forCellWithReuseIdentifier: AppsGridCell.reuseIdentifier)
        view.addSubview(collectionView)
        NSLayoutConstraint.activate([
            collectionView.topAnchor.constraint(equalTo: view.topAnchor),
            collectionView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            collectionView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            collectionView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        reloadApps()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadApps()
    }

    private func reloadApps() {
        apps = SavedWebAppStore.shared.apps
        collectionView?.reloadData()
    }

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int { apps.count }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        let cell = collectionView.dequeueReusableCell(withReuseIdentifier: AppsGridCell.reuseIdentifier, for: indexPath) as! AppsGridCell
        cell.configure(with: apps[indexPath.item])
        return cell
    }

    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard apps.indices.contains(indexPath.item) else { return }
        let app = apps[indexPath.item]
        dismiss(animated: true) {
            BrowserWindowManager.shared.openWebApp(app)
        }
    }

    func collectionView(_ collectionView: UICollectionView, layout collectionViewLayout: UICollectionViewLayout, sizeForItemAt indexPath: IndexPath) -> CGSize {
        let columns: CGFloat = traitCollection.horizontalSizeClass == .regular ? 6 : 4
        let sectionInsets: CGFloat = 32
        let spacing = (columns - 1) * 8
        let width = floor((collectionView.bounds.width - sectionInsets - spacing) / columns)
        return CGSize(width: width, height: 88)
    }

    func collectionView(_ collectionView: UICollectionView, contextMenuConfigurationForItemAt indexPath: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        guard apps.indices.contains(indexPath.item) else { return nil }
        let app = apps[indexPath.item]
        return UIContextMenuConfiguration(identifier: app.id.uuidString as NSString, previewProvider: nil) { _ in
            let uninstall = UIAction(title: NSLocalizedString("Uninstall", comment: ""), image: UIImage(systemName: "trash"), attributes: .destructive) { [weak self] _ in
                SavedWebAppStore.shared.remove(app)
                self?.reloadApps()
            }
            let launchTitle = app.launchesAsApp
                ? NSLocalizedString("Open in Browser Window", comment: "")
                : NSLocalizedString("Launch as App", comment: "")
            let toggleLaunch = UIAction(title: launchTitle, image: UIImage(systemName: "macwindow")) { [weak self] _ in
                var updated = app
                updated.launchesAsApp.toggle()
                SavedWebAppStore.shared.save(updated)
                self?.reloadApps()
            }
            return UIMenu(title: app.title, children: [toggleLaunch, uninstall])
        }
    }

    @objc private func close() { dismiss(animated: true) }
}

private final class AppsGridCell: UICollectionViewCell {
    static let reuseIdentifier = "AppsGridCell"
    private let iconView = UIImageView()
    private let titleLabel = UILabel()

    override init(frame: CGRect) {
        super.init(frame: frame)
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconView.contentMode = .scaleAspectFill
        iconView.backgroundColor = .tertiarySystemGroupedBackground
        iconView.layer.cornerRadius = 14
        iconView.layer.cornerCurve = .continuous
        iconView.clipsToBounds = true
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.font = .systemFont(ofSize: 11, weight: .regular)
        titleLabel.textColor = .label
        titleLabel.textAlignment = .center
        titleLabel.numberOfLines = 2
        titleLabel.lineBreakMode = .byTruncatingTail
        contentView.addSubview(iconView)
        contentView.addSubview(titleLabel)
        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: contentView.topAnchor),
            iconView.centerXAnchor.constraint(equalTo: contentView.centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 60),
            iconView.heightAnchor.constraint(equalToConstant: 60),
            titleLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 5),
            titleLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor),
            titleLabel.trailingAnchor.constraint(equalTo: contentView.trailingAnchor),
            titleLabel.bottomAnchor.constraint(lessThanOrEqualTo: contentView.bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(with app: SavedWebApp) {
        iconView.image = app.iconData.flatMap { UIImage(data: $0) } ?? UIImage(systemName: "globe")
        iconView.tintColor = app.iconData == nil ? .secondaryLabel : nil
        titleLabel.text = app.title
        accessibilityLabel = app.title
    }
}


extension BrowserViewController {
    func presentAppsScreen() {
        let controller = AppsViewController()
        let navigationController = UINavigationController(rootViewController: controller)
        navigationController.navigationBar.prefersLargeTitles = true
        navigationController.modalPresentationStyle = .fullScreen
        present(navigationController, animated: true)
    }

    func presentCreateShortcut(for url: URL, title: String, icon: UIImage?) {
        let controller = CreateShortcutViewController(url: url, title: title, icon: icon)
        controller.modalPresentationStyle = .formSheet
        present(controller, animated: true)
    }
}
