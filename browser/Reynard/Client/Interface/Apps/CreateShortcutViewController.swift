import UIKit

private func configureShortcutPrimaryButton(_ button: UIButton, title: String) {
    if #available(iOS 15.0, *) {
        var configuration = UIButton.Configuration.filled()
        configuration.title = title
        configuration.baseBackgroundColor = .systemBlue
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .medium
        button.configuration = configuration
    } else {
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = .systemBlue
        button.layer.cornerRadius = 8
        button.clipsToBounds = true
        button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 16, bottom: 10, right: 16)
    }
}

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
    private static let skipConfirmationKey = "com.minh-ton.Reynard.skipShortcutCreationConfirmation"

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

        let createButton = UIButton(type: .system)
        configureShortcutPrimaryButton(createButton, title: NSLocalizedString("Create", comment: ""))
        createButton.addTarget(self, action: #selector(createShortcut), for: .touchUpInside)
        navigationItem.rightBarButtonItem = UIBarButtonItem(customView: createButton)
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
        guard UserDefaults.standard.bool(forKey: Self.skipConfirmationKey) else {
            let confirmation = ShortcutCreationConfirmationViewController()
            confirmation.onContinue = { [weak self] dontShowAgain in
                if dontShowAgain {
                    UserDefaults.standard.set(true, forKey: Self.skipConfirmationKey)
                }
                self?.saveShortcut()
            }
            confirmation.modalPresentationStyle = .overFullScreen
            confirmation.modalTransitionStyle = .crossDissolve
            present(confirmation, animated: true)
            return
        }
        saveShortcut()
    }

    private func saveShortcut() {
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
            message: NSLocalizedString("Would you like to open the Apps screen now? You can also find it later by pressing and holding the Reynard icon on your Home Screen and choosing Apps.", comment: ""),
            preferredStyle: .alert
        )
        alert.view.tintColor = .systemBlue
        let openApps = UIAlertAction(title: NSLocalizedString("Yes", comment: ""), style: .default) { [weak self] _ in
            self?.dismiss(animated: true) {
                BrowserWindowManager.shared.openAppsScreenInNewWindow()
            }
        }
        let notNow = UIAlertAction(title: NSLocalizedString("No", comment: ""), style: .cancel) { [weak self] _ in
            self?.dismiss(animated: true)
        }
        alert.addAction(notNow)
        alert.addAction(openApps)
        alert.preferredAction = openApps
        present(alert, animated: true)
    }

    @objc private func cancel() {
        dismiss(animated: true)
    }
}

@MainActor
private final class ShortcutCreationConfirmationViewController: UIViewController {
    var onContinue: ((Bool) -> Void)?
    private var dontShowAgain = false
    private let checkboxButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.38)

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = .secondarySystemGroupedBackground
        card.layer.cornerRadius = 22
        card.layer.cornerCurve = .continuous

        let titleLabel = UILabel()
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        titleLabel.text = NSLocalizedString("Create this shortcut?", comment: "")
        titleLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        titleLabel.textColor = .label

        let messageLabel = UILabel()
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.text = NSLocalizedString("Reynard will save this website to your Apps collection. You can change its icon and launch behavior later by creating another shortcut.", comment: "")
        messageLabel.font = .preferredFont(forTextStyle: .body)
        messageLabel.textColor = .secondaryLabel
        messageLabel.numberOfLines = 0

        checkboxButton.translatesAutoresizingMaskIntoConstraints = false
        checkboxButton.contentHorizontalAlignment = .leading
        checkboxButton.addTarget(self, action: #selector(toggleDontShowAgain), for: .touchUpInside)
        updateCheckbox()

        let checkboxLabel = UILabel()
        checkboxLabel.translatesAutoresizingMaskIntoConstraints = false
        checkboxLabel.text = NSLocalizedString("Don't show this again", comment: "")
        checkboxLabel.font = .preferredFont(forTextStyle: .subheadline)
        checkboxLabel.textColor = .label
        checkboxLabel.isUserInteractionEnabled = true
        checkboxLabel.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(toggleDontShowAgain)))

        let checkboxRow = UIStackView(arrangedSubviews: [checkboxButton, checkboxLabel])
        checkboxRow.translatesAutoresizingMaskIntoConstraints = false
        checkboxRow.axis = .horizontal
        checkboxRow.alignment = .center
        checkboxRow.spacing = 8

        let cancelButton = UIButton(type: .system)
        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.setTitle(NSLocalizedString("Cancel", comment: ""), for: .normal)
        cancelButton.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        cancelButton.addTarget(self, action: #selector(cancel), for: .touchUpInside)

        let continueButton = UIButton(type: .system)
        continueButton.translatesAutoresizingMaskIntoConstraints = false
        configureShortcutPrimaryButton(continueButton, title: NSLocalizedString("Continue", comment: ""))
        continueButton.addTarget(self, action: #selector(continueCreation), for: .touchUpInside)

        let buttons = UIStackView(arrangedSubviews: [cancelButton, continueButton])
        buttons.translatesAutoresizingMaskIntoConstraints = false
        buttons.axis = .horizontal
        buttons.distribution = .fillEqually
        buttons.spacing = 12

        let stack = UIStackView(arrangedSubviews: [titleLabel, messageLabel, checkboxRow, buttons])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 18

        view.addSubview(card)
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            card.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.84),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 360),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),
            checkboxButton.widthAnchor.constraint(equalToConstant: 28),
            checkboxButton.heightAnchor.constraint(equalToConstant: 28),
            buttons.heightAnchor.constraint(equalToConstant: 48)
        ])
    }

    private func updateCheckbox() {
        checkboxButton.setImage(
            UIImage(systemName: dontShowAgain ? "checkmark.square.fill" : "square"),
            for: .normal
        )
        checkboxButton.tintColor = dontShowAgain ? .systemBlue : .secondaryLabel
        checkboxButton.accessibilityLabel = NSLocalizedString("Don't show this again", comment: "")
        checkboxButton.accessibilityValue = dontShowAgain ? NSLocalizedString("Checked", comment: "") : NSLocalizedString("Unchecked", comment: "")
    }

    @objc private func toggleDontShowAgain() {
        dontShowAgain.toggle()
        updateCheckbox()
    }

    @objc private func cancel() {
        dismiss(animated: true)
    }

    @objc private func continueCreation() {
        let callback = onContinue
        let selectedDontShowAgain = dontShowAgain
        dismiss(animated: true) {
            callback?(selectedDontShowAgain)
        }
    }
}
