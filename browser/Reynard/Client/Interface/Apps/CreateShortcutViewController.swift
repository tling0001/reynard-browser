import SwiftUI
import UIKit

@MainActor
final class CreateShortcutViewController: UIHostingController<ShortcutCreatorView> {
    init(url: URL, title: String, icon: UIImage?, onCreated: ((SavedWebApp) -> Void)? = nil) {
        super.init(rootView: ShortcutCreatorView(
            url: url,
            pageTitle: title,
            icon: icon,
            onCreated: onCreated
        ))
        view.backgroundColor = .systemGroupedBackground
    }

    @objc required dynamic init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

private struct ShortcutCreatorView: View {
    @Environment(\.presentationMode) private var presentationMode

    private let url: URL
    private let onCreated: ((SavedWebApp) -> Void)?
    private let skipConfirmationKey = "com.minh-ton.Reynard.skipShortcutCreationConfirmation"

    @State private var name: String
    @State private var iconImage: UIImage?
    @State private var launchesAsApp = false
    @State private var isImagePickerPresented = false
    @State private var isConfirmationPresented = false
    @State private var isCreatedAlertPresented = false

    init(url: URL, pageTitle: String, icon: UIImage?, onCreated: ((SavedWebApp) -> Void)?) {
        self.url = url
        self.onCreated = onCreated
        _name = State(initialValue: pageTitle.isEmpty ? (url.host ?? url.absoluteString) : pageTitle)
        _iconImage = State(initialValue: icon)
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    HStack {
                        Spacer()
                        Button {
                            isImagePickerPresented = true
                        } label: {
                            Group {
                                if let iconImage {
                                    Image(uiImage: iconImage)
                                        .resizable()
                                        .scaledToFill()
                                } else {
                                    Image(systemName: "globe")
                                        .resizable()
                                        .scaledToFit()
                                        .padding(20)
                                        .foregroundColor(.secondary)
                                }
                            }
                            .frame(width: 88, height: 88)
                            .background(Color(uiColor: .tertiarySystemGroupedBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .accessibilityLabel("Choose web app icon")
                        }
                        .buttonStyle(PlainButtonStyle())
                        Spacer()
                    }
                    .padding(.vertical, 8)
                } footer: {
                    Text("Choose an icon for this saved web app.")
                }

                Section(header: Text("Website")) {
                    TextField("App Name", text: $name)
                        .textInputAutocapitalization(.words)
                    Text(url.absoluteString)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                        .textSelection(.enabled)
                }

                Section {
                    Toggle("Launch as App", isOn: $launchesAsApp)
                } footer: {
                    Text("Opens this website in a separate window without the browser toolbar.")
                }
            }
            .navigationBarTitle("Create Shortcut", displayMode: .inline)
            .navigationBarItems(
                leading: Button("Cancel") { dismiss() },
                trailing: Button("Create") { createTapped() }
            )
            .sheet(isPresented: $isImagePickerPresented) {
                ShortcutImagePicker(image: $iconImage)
            }
            .alert(isPresented: $isCreatedAlertPresented) {
                Alert(
                    title: Text("Shortcut Created"),
                    message: Text("The website has been added to your Apps collection."),
                    primaryButton: .default(Text("Open Apps"), action: openApps),
                    secondaryButton: .cancel(Text("Done"), action: dismiss)
                )
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .modifier(
            ShortcutConfirmationModifier(
                isPresented: $isConfirmationPresented,
                onCreate: saveShortcut,
                onSkipConfirmation: {
                    UserDefaults.standard.set(true, forKey: skipConfirmationKey)
                    saveShortcut()
                }
            )
        )
    }

    private func createTapped() {
        if UserDefaults.standard.bool(forKey: skipConfirmationKey) {
            saveShortcut()
        } else {
            isConfirmationPresented = true
        }
    }

    private func saveShortcut() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let savedApp = SavedWebApp(
            title: trimmedName.isEmpty ? (url.host ?? url.absoluteString) : trimmedName,
            urlString: url.absoluteString,
            iconData: encodedIcon(),
            launchesAsApp: launchesAsApp
        )
        SavedWebAppStore.shared.save(savedApp)
        onCreated?(savedApp)
        isCreatedAlertPresented = true
    }

    private func encodedIcon() -> Data? {
        guard let iconImage else { return nil }
        let targetSize = CGSize(width: 180, height: 180)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            let scale = max(targetSize.width / iconImage.size.width, targetSize.height / iconImage.size.height)
            let drawSize = CGSize(width: iconImage.size.width * scale, height: iconImage.size.height * scale)
            let origin = CGPoint(
                x: (targetSize.width - drawSize.width) / 2,
                y: (targetSize.height - drawSize.height) / 2
            )
            iconImage.draw(in: CGRect(origin: origin, size: drawSize))
        }.pngData()
    }

    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
    }

    private func openApps() {
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            BrowserWindowManager.shared.openAppsScreenInNewWindow()
        }
    }
}

private struct ShortcutConfirmationModifier: ViewModifier {
    @Binding var isPresented: Bool
    let onCreate: () -> Void
    let onSkipConfirmation: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 15.0, *) {
            content.confirmationDialog(
                "Create this shortcut?",
                isPresented: $isPresented,
                titleVisibility: .visible
            ) {
                Button("Create", action: onCreate)
                Button("Don't ask again", action: onSkipConfirmation)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Reynard will save this website to your Apps collection. You can change its icon and launch behavior later.")
            }
        } else {
            content.alert(isPresented: $isPresented) {
                Alert(
                    title: Text("Create this shortcut?"),
                    message: Text("Reynard will save this website to your Apps collection."),
                    primaryButton: .default(Text("Create"), action: onCreate),
                    secondaryButton: .cancel()
                )
            }
        }
    }
}

private struct ShortcutImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let parent: ShortcutImagePicker

        init(parent: ShortcutImagePicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            parent.image = info[.originalImage] as? UIImage
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}
