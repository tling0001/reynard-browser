//
//  SceneDelegate.swift
//  Reynard
//
//  Created by Minh Ton on 1/2/26.
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var browserWindow: BrowserWindow?
    
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = (scene as? UIWindowScene) else { return }
        
        let draggedTabID = connectionOptions.userActivities.lazy.compactMap(\.draggedTabID).first
        let appsScreenActivity = connectionOptions.userActivities.first {
            $0.activityType == BrowserWindowManager.appsScreenActivityType
        }
        let shortcutActivity = connectionOptions.userActivities.first {
            $0.activityType == BrowserWindowManager.webAppActivityType
        }
        let shortcutID = shortcutActivity?.userInfo?["shortcutID"] as? String
        let savedShortcut = shortcutID.flatMap(UUID.init(uuidString:)).flatMap {
            SavedWebAppStore.shared.app(withID: $0)
        }
        let browserWindow = BrowserWindowManager.shared.connect(
            windowScene,
            draggedTabID: draggedTabID,
            standaloneShortcut: savedShortcut
        )
        window = browserWindow.window
        self.browserWindow = browserWindow
        
        handleIncomingURLContexts(connectionOptions.urlContexts)
        if appsScreenActivity != nil || connectionOptions.shortcutItem?.type == BrowserWindowManager.appsQuickActionType {
            DispatchQueue.main.async {
                browserWindow.browser.presentAppsScreen()
            }
        }
    }
    
    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        handleIncomingURLContexts(URLContexts)
    }

    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        guard shortcutItem.type == BrowserWindowManager.appsQuickActionType else {
            completionHandler(false)
            return
        }
        BrowserWindowManager.shared.presentAppsScreen()
        completionHandler(true)
    }
    
    func sceneDidDisconnect(_ scene: UIScene) {
        guard let browserWindow else {
            return
        }
        
        BrowserWindowManager.shared.disconnect(browserWindow)
        self.browserWindow = nil
        window = nil
    }
    
    func sceneDidBecomeActive(_ scene: UIScene) {
        guard let browserWindow else {
            return
        }
        
        BrowserWindowManager.shared.activate(browserWindow)
        browserWindow.sceneDidBecomeActive()
    }
    
    func sceneWillResignActive(_ scene: UIScene) {
        browserWindow?.sceneWillResignActive()
    }
    
    func windowScene(
        _ windowScene: UIWindowScene,
        didUpdate previousCoordinateSpace: UICoordinateSpace,
        interfaceOrientation previousInterfaceOrientation: UIInterfaceOrientation,
        traitCollection previousTraitCollection: UITraitCollection
    ) {
        browserWindow?.interfaceOrientationDidChange(to: windowScene.interfaceOrientation)
    }
    
    func sceneWillEnterForeground(_ scene: UIScene) {
        browserWindow?.setForeground(true)
    }
    
    func sceneDidEnterBackground(_ scene: UIScene) {
        browserWindow?.setForeground(false)
    }
    
    private func handleIncomingURLContexts(_ urlContexts: Set<UIOpenURLContext>) {
        guard let incomingURL = urlContexts.first?.url,
              let resolvedURL = resolvedBrowserURL(from: incomingURL) else {
            return
        }
        
        browserWindow?.openExternalURL(resolvedURL)
    }
    
    private func resolvedBrowserURL(from incomingURL: URL) -> URL? {
        guard let scheme = incomingURL.scheme?.lowercased() else {
            return nil
        }

        if scheme == "http" || scheme == "https" || scheme == "file" {
            return incomingURL
        }

        guard scheme == "reynard",
              let components = URLComponents(url: incomingURL, resolvingAgainstBaseURL: false) else {
            return nil
        }

        // Canonical format: reynard://open?url=https%3A%2F%2Fexample.com
        // Also accept the previous query-only format and reynard://url=<encoded URL>.
        let encodedURL = components.queryItems?.first(where: { $0.name == "url" })?.value
            ?? components.host.flatMap { $0.hasPrefix("url=") ? String($0.dropFirst(4)) : nil }?.removingPercentEncoding
            ?? components.path.split(separator: "/", omittingEmptySubsequences: true).first
                .flatMap { $0.hasPrefix("url=") ? String($0.dropFirst(4)).removingPercentEncoding : nil }

        guard let encodedURL,
              let destination = URL(string: encodedURL),
              let destinationScheme = destination.scheme?.lowercased(),
              ["http", "https", "file"].contains(destinationScheme) else {
            return nil
        }

        return destination
    }
}
