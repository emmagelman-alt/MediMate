import Foundation
import os
import SwiftData
import UIKit

/// Keeps MEDI's saved medicines, Rx numbers, label photos, dose history and health profile encrypted whenever
/// the iPhone is locked (iOS "complete" Data Protection). Without this, iOS only keeps them encrypted until
/// the first unlock after the iPhone restarts.
///
/// They all live in MEDI's Application Support folder. A new file takes the protection of the folder it's
/// made in, so protecting the folder covers SwiftData's database, its -wal and -shm files and new label
/// photos. Files already there are protected one by one.
@MainActor
enum DataProtection {
    private static let log = Logger(subsystem: "com.emmagelman.medi", category: "storage")

    /// Whether protected files can be read: false from about 10 seconds after the iPhone locks until it's
    /// unlocked again.
    static var isAvailable: Bool { UIApplication.shared.isProtectedDataAvailable }

    /// Gives MEDI's storage folder, and everything already in it, complete protection.
    static func protectStoredFiles(in folder: URL = .applicationSupportDirectory) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            log.error("Couldn't create the storage folder: \(error.localizedDescription, privacy: .public)")
            return
        }
        for item in [folder] + storedItems(in: folder) {
            do {
                try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: item.path)
            } catch {
                log.error("Couldn't protect \(item.lastPathComponent, privacy: .public): \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    /// Everything inside `folder`, hidden items included: SwiftData keeps label photos in a hidden
    /// ".default_SUPPORT" folder next to the database.
    static func storedItems(in folder: URL) -> [URL] {
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) else { return [] }
        return walker.compactMap { $0 as? URL }
    }

    /// When the iPhone is unlocked, records doses confirmed on the Lock Screen while it was locked, and reads
    /// the health profile again if it couldn't be read before.
    static func startWatching() {
        _ = NotificationCenter.default.addObserver(forName: UIApplication.protectedDataDidBecomeAvailableNotification,
                                                   object: nil, queue: .main) { _ in
            Task { @MainActor in
                HealthProfileStore.shared.reloadIfNeeded()
                guard !PendingDoses.all().isEmpty else { return }
                // Setting the reminders again records the waiting doses first.
                await ReminderService.shared.rescheduleAll(context: AppModel.container.mainContext)
            }
        }
    }
}

/// Doses confirmed with "Taken" (on the alarm or a notification) while the iPhone was locked. The saved
/// medicines can't be opened then, so MEDI keeps just the dose's time and when Taken was pressed, and
/// records the dose once the iPhone is unlocked. Nothing here names a medicine.
enum PendingDoses {
    static let key = "pendingTakenDoses"

    /// Dose key → when Taken was pressed.
    static func all(defaults: UserDefaults = .standard) -> [String: Date] {
        defaults.dictionary(forKey: key) as? [String: Date] ?? [:]
    }

    static func add(_ slotKey: String, takenAt: Date, defaults: UserDefaults = .standard) {
        var doses = all(defaults: defaults)
        // Pressed twice: keep the first time.
        doses[slotKey] = min(doses[slotKey] ?? takenAt, takenAt)
        defaults.set(doses, forKey: key)
    }

    static func remove(_ slotKey: String, defaults: UserDefaults = .standard) {
        var doses = all(defaults: defaults)
        doses[slotKey] = nil
        if doses.isEmpty { defaults.removeObject(forKey: key) } else { defaults.set(doses, forKey: key) }
    }
}
