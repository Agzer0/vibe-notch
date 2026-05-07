//
//  NotificationManager.swift
//  ClaudeIsland
//
//  UNUserNotificationCenter wrapper for permission-request push notifications
//

import AppKit
import UserNotifications
import os.log

private let logger = Logger(subsystem: "com.claudeisland", category: "Notification")

final class NotificationManager: @unchecked Sendable {
    static let shared = NotificationManager()
    private let lock = NSLock()
    private var _authorized = false
    private var authorized: Bool {
        get { lock.withLock { _authorized } }
        set { lock.withLock { _authorized = newValue } }
    }

    private init() {}

    func requestAuthorization() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { [self] granted, error in
            self.lock.withLock { self._authorized = granted }
            if let error {
                logger.warning("Notification authorization denied: \(error.localizedDescription)")
            } else {
                logger.info("Notification authorization: \(granted ? "granted" : "denied")")
            }
        }
    }

    func send(title: String, body: String, sound: UNNotificationSound? = .default) {
        guard authorized else {
            logger.debug("Notification skipped (not authorized): \(title)")
            return
        }

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if let sound { content.sound = sound }

        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil  // Deliver immediately
        )

        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                logger.warning("Failed to deliver notification: \(error.localizedDescription)")
            }
        }
    }

    func setupDelegate() {
        UNUserNotificationCenter.current().delegate = NotificationDelegate.shared
    }
}

private final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationDelegate()
    private override init() {}

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        // UNUserNotificationCenterDelegate calls this on a background queue.
        // NSApplication.activate must be called from the main thread.
        DispatchQueue.main.async {
            NSApplication.shared.activate(ignoringOtherApps: true)
            completionHandler()
        }
    }
}
