import UIKit
import GeckoView
import UniformTypeIdentifiers
import MobileCoreServices

private struct GeckoCertificateRecord: Decodable {
    let dbKey: String
    let subject: String?
    let nickname: String?
}

final class CertificateTrustViewController: SettingsTableViewController {
    private var certificates: [GeckoCertificateRecord] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Trusted Certificates", comment: "")
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: NSLocalizedString("Import", comment: ""), style: .plain, target: self, action: #selector(importCertificate))
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cert")
        refresh()
    }

    private func refresh() {
        Task { @MainActor in
            do {
                let result = try await GeckoRuntime.query(type: "Reynard:CertDB:List")
                let data = try JSONSerialization.data(withJSONObject: result ?? [], options: [.fragmentsAllowed])
                certificates = try JSONDecoder().decode([GeckoCertificateRecord].self, from: data)
                tableView.reloadData()
            } catch { presentError(error.localizedDescription) }
        }
    }

    @objc private func importCertificate() {
        let picker: UIDocumentPickerViewController
        if #available(iOS 14.0, *) {
            picker = UIDocumentPickerViewController(forOpeningContentTypes: [.data, .plainText], asCopy: true)
        } else {
            picker = UIDocumentPickerViewController(documentTypes: [kUTTypeData as String, kUTTypePlainText as String], in: .import)
        }
        picker.allowsMultipleSelection = true
        picker.delegate = self
        present(picker, animated: true)
    }

    private func importFiles(_ urls: [URL]) {
        Task { @MainActor in
            do {
                var certificateBase64: [String] = []
                for url in urls {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    let text = String(data: data, encoding: .utf8)
                    if let text, text.contains("-----BEGIN CERTIFICATE-----") {
                        let blocks = text.components(separatedBy: "-----BEGIN CERTIFICATE-----").dropFirst()
                        for block in blocks {
                            guard let end = block.range(of: "-----END CERTIFICATE-----") else { continue }
                            let body = block[..<end.lowerBound].filter { !$0.isWhitespace }
                            if !body.isEmpty { certificateBase64.append(String(body)) }
                        }
                    } else {
                        certificateBase64.append(data.base64EncodedString())
                    }
                }
                guard !certificateBase64.isEmpty else {
                    throw NSError(domain: "ReynardCertificate", code: 1, userInfo: [NSLocalizedDescriptionKey: NSLocalizedString("No certificates were found in the selected file.", comment: "")])
                }
                _ = try await GeckoRuntime.query(type: "Reynard:CertDB:Import", message: ["certificates": certificateBase64])
                refresh()
            } catch { presentError(error.localizedDescription) }
        }
    }

    private func presentError(_ message: String) {
        let alert = UIAlertController(title: NSLocalizedString("Certificate Error", comment: ""), message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default))
        present(alert, animated: true)
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { certificates.count }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cert", for: indexPath)
        let record = certificates[indexPath.row]
        cell.textLabel?.text = record.nickname ?? record.subject ?? NSLocalizedString("Certificate", comment: "")
        cell.accessoryType = .none
        return cell
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let key = certificates[indexPath.row].dbKey
        Task { @MainActor in
            do {
                _ = try await GeckoRuntime.query(type: "Reynard:CertDB:Remove", message: ["dbKey": key])
                refresh()
            } catch { presentError(error.localizedDescription) }
        }
    }
}

extension CertificateTrustViewController: UIDocumentPickerDelegate {
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { importFiles(urls) }
}
