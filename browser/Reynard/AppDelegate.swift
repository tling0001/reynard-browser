//
//  AppDelegate.swift
//  Reynard
//
//  Created by Minh Ton on 1/2/26.
//

import UIKit

class AppDelegate: UIResponder, UIApplicationDelegate {
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        JITController.shared.startBackgroundAudioIfNeeded()
        PrivacyResetCoordinator.resetAtProcessLaunch()

        // iOS posts this when the device is locked and protected data becomes
        // unavailable. Unlike ordinary app switching, this is a privacy boundary.
        NotificationCenter.default.addObserver(
            forName: UIApplication.protectedDataWillBecomeUnavailableNotification,
            object: nil,
            queue: .main
        ) { _ in
            PrivacyResetCoordinator.noteDeviceLock()
        }
        return true
    }
    
    func applicationWillTerminate(_ application: UIApplication) {
        PrivacyResetCoordinator.resetOnExplicitClose()
    }

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
    
    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {}
}
