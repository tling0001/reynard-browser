//
//  ReynardHomeScreenActivityItem.swift
//  Reynard
//
//  Bridges Gecko pages into the system Add to Home Screen activity.
//

import BrowserEngineKit
import SafariServices
import UIKit

@available(iOS 18.2, *)
final class ReynardHomeScreenActivityItem: NSObject, SFAddToHomeScreenActivityItem {
    let url: URL
    let title: String
    let iconItemProvider: NSItemProvider?

    private let manifestData: Data?
    private let manifestURL: URL?

    init(
        url: URL,
        title: String,
        icon: UIImage?,
        manifestData: Data?,
        manifestURL: URL?
    ) {
        self.url = url
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? url.host ?? url.absoluteString
            : title
        self.iconItemProvider = icon.map { NSItemProvider(object: $0) }
        self.manifestData = manifestData
        self.manifestURL = manifestURL
        super.init()
    }

    func getHomeScreenWebAppInfo(
        completionHandler: @escaping @Sendable (SFAddToHomeScreenInfo?) -> Void
    ) {
        guard let manifestData,
              let manifestURL,
              let manifest = BEWebAppManifest(jsonData: manifestData, manifestURL: manifestURL) else {
            completionHandler(nil)
            return
        }

        let info = SFAddToHomeScreenInfo(manifest: manifest)

        // Gecko's cookie store is separate from Foundation's shared cookie storage.
        // Do not substitute unrelated URLSession cookies; an empty list is safer
        // than transferring credentials from a different browsing context.
        info.websiteCookies = []
        completionHandler(info)
    }
}
