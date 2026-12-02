import UIKit

@MainActor
final class CreateShortcutViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let pageURL: URL
    private let pageTitle: String
    private var iconImage: UIImage?
    private let onCreated: ((SavedWebApp) -> Void)?

    private let iconButton = UIButton(type: .system)
    private let titleField = UITextField()
    private let launchAsAppSwitch = UISwitch()
    private let launchAsAppLabel = UILabel()

    init(url: URL, title: String, icon: UIImage?, onCreated: ((SavedWebApp) -> Void)? = nil) {
        pageURL = url
        pageTitle = title
        iconImage = icon
        self.onCreated = onCreated
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Create Shortcut", comment: "")
        view.backgroundColor = .systemGroupedBackground
        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancel))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: NSLocalizedString("Create", comment: ""), style: .done, target: self, action: #selector(createShortcut))
        buildInterface()
    }

    private func buildInterface() {
        let iconContainer = UIView()
        iconContainer.translatesAutoresizingMaskIntoConstraints = false
        iconButton.translatesAutoresizingMaskIntoConstraints = false
        iconButton.backgroundColor = .secondarySystemGroupedBackground
        iconButton.layer.cornerRadius = 14
        iconButton.layer.cornerCurve = .continuous
        iconButton.clipsToBounds = true
        iconButton.imageView?.contentMode = .scaleAspectFill
        iconButton.addTarget(self, action: #selector(selectIcon), for: .touchUpInside)
        updateIcon()
        iconContainer.addSubview(iconButton)

        let changeHint = UILabel()
        changeHint.translatesAutoresizingMaskIntoConstraints = false
        changeHint.text = NSLocalizedString("Tap the icon to choose a different image", comment: "")
        changeHint.font = .preferredFont(forTextStyle: .footnote)
        changeHint.textColor = .secondaryLabel
        changeHint.textAlignment = .center

        titleField.translatesAutoresizingMaskIntoConstraints = false
        titleField.borderStyle = .roundedRect
        titleField.placeholder = NSLocalizedString("Shortcut Name", comment: "")
        titleField.text = pageTitle.isEmpty ? (pageURL.host ?? pageURL.absoluteString) : pageTitle
        titleField.clearButtonMode = .whileEditing
        titleField.returnKeyType = .done

        let urlLabel = UILabel()
        urlLabel.translatesAutoresizingMaskIntoConstraints = false
        urlLabel.text = pageURL.absoluteString
        urlLabel.font = .preferredFont(forTextStyle: .footnote)
        urlLabel.textColor = .secondaryLabel
        urlLabel.numberOfLines = 2
        urlLabel.lineBreakMode = .byTruncatingMiddle

        launchAsAppLabel.translatesAutoresizingMaskIntoConstraints = false
        launchAsAppLabel.text = NSLocalizedString("Launch as App", comment: "")
        launchAsAppLabel.font = .preferredFont(forTextStyle: .body)
        launchAsAppLabel.textColor = .label
        launchAsAppSwitch.translatesAutoresizingMaskIntoConstraints = false
        launchAsAppSwitch.isOn = false

        let launchRow = UIStackView(arrangedSubviews: [launchAsAppLabel, launchAsAppSwitch])
        launchRow.translatesAutoresizingMaskIntoConstraints = false
        launchRow.axis = .horizontal
        launchRow.alignment = .center
        launchRow.distribution = .equalSpacing

        let stack = UIStackView(arrangedSubviews: [iconContainer, changeHint, titleField, urlLabel, launchRow])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 18
        view.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 28),
            stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
            iconContainer.heightAnchor.constraint(equalToConstant: 104),
            iconButton.centerXAnchor.constraint(equalTo: iconContainer.centerXAnchor),
            iconButton.centerYAnchor.constraint(equalTo: iconContainer.centerYAnchor),
            iconButton.widthAnchor.constraint(equalToConstant: 88),
            iconButton.heightAnchor.constraint(equalToConstant: 88),
            titleField.heightAnchor.constraint(equalToConstant: 44),
            launchRow.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
    }

    private func updateIcon() {
        let image = iconImage ?? UIImage(systemName: "globe")
        iconButton.setImage(image, for: .normal)
        iconButton.tintColor = iconImage == nil ? .secondaryLabel : nil
        iconButton.imageView?.contentMode = .scaleAspectFill
        iconButton.accessibilityLabel = NSLocalizedString("Choose shortcut icon", comment: "")
    }

    @objc private func selectIcon() {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = self
        picker.allowsEditing = false
        present(picker, animated: true)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        if let image = info[.originalImage] as? UIImage {
            iconImage = image
            updateIcon()
        }
        picker.dismiss(animated: true)
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true)
    }

    private func encodedShortcutIcon() -> Data? {
        guard let iconImage else { return nil }
        let targetSize = CGSize(width: 180, height: 180)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let image = renderer.image { _ in
            let scale = max(targetSize.width / iconImage.size.width, targetSize.height / iconImage.size.height)
            let drawSize = CGSize(width: iconImage.size.width * scale, height: iconImage.size.height * scale)
            let origin = CGPoint(
                x: (targetSize.width - drawSize.width) / 2,
                y: (targetSize.height - drawSize.height) / 2
            )
            iconImage.draw(in: CGRect(origin: origin, size: drawSize))
        }
        return image.pngData()
    }

    @objc private func createShortcut() {
        let name = titleField.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let shortcut = SavedWebApp(
            title: name.isEmpty ? (pageURL.host ?? pageURL.absoluteString) : name,
            urlString: pageURL.absoluteString,
            iconData: encodedShortcutIcon(),
            launchesAsApp: launchAsAppSwitch.isOn
        )
        SavedWebAppStore.shared.save(shortcut)
        onCreated?(shortcut)

        let alert = UIAlertController(
            title: NSLocalizedString("Shortcut Created", comment: ""),
            message: NSLocalizedString("To access your shortcut, press and hold the Reynard icon on your Home Screen, then tap Apps.", comment: ""),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default) { [weak self] _ in
            self?.dismiss(animated: true)
        })
        present(alert, animated: true)
    }

    @objc private func cancel() {
        dismiss(animated: true)
    }
}
