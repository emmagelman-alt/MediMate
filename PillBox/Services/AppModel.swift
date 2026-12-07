import Foundation
import os
import SwiftData
import SwiftUI

enum AppModel {
    /// Set when the saved medicines couldn't be opened. MEDI then runs on an empty, temporary store so it
    /// can explain the problem, and never touches the saved file or clears the alarms already set.
    @MainActor static private(set) var storeError: String?

    @MainActor static let container: ModelContainer = {
        let schema = Schema(versionedSchema: MediSchemaV1.self)
        #if DEBUG
        // Screenshots run on an empty, throwaway store. The App Store build ignores this.
        let inMemory = ProcessInfo.processInfo.arguments.contains("-inMemory")
        #else
        let inMemory = false
        #endif
        // Encrypt the saved medicines whenever the iPhone is locked, before SwiftData opens them.
        if !inMemory { DataProtection.protectStoredFiles() }
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, migrationPlan: MediMigrationPlan.self, configurations: config)
        } catch {
            Logger(subsystem: "com.emmagelman.medi", category: "storage")
                .fault("Could not open the saved medicines: \(error.localizedDescription, privacy: .public)")
            storeError = error.localizedDescription
            // An in-memory store of the same models only fails if the models themselves are broken, which
            // the unit tests catch before release.
            return try! ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true))
        }
    }()

    /// `-screen <name>` opens straight to one screen, for screenshots. Debug builds only.
    static var launchScreen: String? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screen"), i + 1 < args.count else { return nil }
        return args[i + 1]
        #else
        return nil
        #endif
    }

    /// `-cameraDenied` shows the scan page as if camera access were turned off, since the simulator
    /// has no camera to deny. Debug builds only.
    static var forceCameraDenied: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-cameraDenied")
        #else
        false
        #endif
    }
}

/// Home, Add (scan a bottle), Pill box, Profile and Settings in the bottom bar. `.meds` is the Profile tab.
enum AppTab: Hashable { case today, add, pillBox, meds, settings }

/// App-wide navigation state, so alarms and notifications can open the right screen.
@MainActor
@Observable
final class AppRouter {
    static let shared = AppRouter()

    var tab: AppTab = .today
    /// The dose time shown full-screen on the "Take your meds" screen.
    var activeSlotKey: String?
    var showSnoozeOnOpen = false
    var showScanner = false
    var showAlerts = false
    /// Sample label to read automatically when the scanner opens (demo and screenshots).
    var scanDemoAsset: String?
    var medsPath = NavigationPath()
    /// A save that failed, worded for the person. Shown by `reportsSaveErrors()`.
    var saveError: String?
    /// Doses whose part of the day is over and whose screen was closed with "Close for now", so the
    /// regular check doesn't cover the screen with them again while MEDI stays open.
    var closedForNow: Set<String> = []

    func openTakeScreen(slotKey: String, snooze: Bool = false) {
        showSnoozeOnOpen = snooze
        activeSlotKey = slotKey
        // Remembered on disk too: stopping the alarm on a locked phone, or closing the app, mustn't
        // let the dose slip by. The screen comes back the next time the app opens.
        UserDefaults.standard.set(slotKey, forKey: Self.awaitingKey)
    }

    /// The dose whose alarm was stopped but which hasn't been confirmed or snoozed yet.
    static let awaitingKey = "awaitingConfirmSlotKey"
    static var awaitingSlotKey: String? { UserDefaults.standard.string(forKey: awaitingKey) }

    /// Called once a dose is confirmed or snoozed.
    func doneWithTakeScreen(slotKey: String) {
        if activeSlotKey == slotKey { activeSlotKey = nil }
        if Self.awaitingSlotKey == slotKey { UserDefaults.standard.removeObject(forKey: Self.awaitingKey) }
    }

    /// Closes the screen of a dose that can't be snoozed any more, without marking it taken.
    func closeForNow(slotKey: String) {
        closedForNow.insert(slotKey)
        doneWithTakeScreen(slotKey: slotKey)
    }
}

/// Shared actions used by screens, alarms and notifications.
@MainActor
enum DoseActions {
    /// Records a dose as taken. Its reminders are cleared only once that's safely saved: if saving fails,
    /// the reminders stay on and the person is told, so a dose is never silently lost. Returns whether the
    /// dose is recorded.
    @discardableResult
    static func markTaken(slotKey: String, takenAt: Date = Date(), context: ModelContext) -> Bool {
        do {
            let existing = try context.fetch(FetchDescriptor<DoseLog>(predicate: #Predicate { $0.slotKey == slotKey }))
            if existing.isEmpty {
                let meds = try context.fetch(FetchDescriptor<Medication>())
                var ids: [UUID] = []
                if let (day, minutes) = Scheduler.parse(key: slotKey),
                   let slot = Scheduler.slots(on: day, meds: meds).first(where: { $0.minutes == minutes }) {
                    for med in slot.meds {
                        ids.append(med.id)
                        // Count pills down from the bottle that expires first.
                        var toTake = med.pillsPerDose
                        for bottle in med.activeBottles where toTake > 0 {
                            let used = min(toTake, bottle.pillsRemaining)
                            bottle.pillsRemaining -= used
                            toTake -= used
                        }
                    }
                }
                context.insert(DoseLog(slotKey: slotKey, medicationIDs: ids, takenAt: takenAt))
                try context.save()
            }
        } catch {
            Logger(subsystem: "com.emmagelman.medi", category: "storage")
                .error("Couldn't record dose \(slotKey, privacy: .public): \(error.localizedDescription, privacy: .public)")
            context.rollback()
            AppRouter.shared.saveError = "MEDI couldn't record this dose, so its reminders are still on. Try again in a moment."
            return false
        }
        SnoozeStore.set(slotKey, until: nil)
        ReminderService.shared.cancelReminders(for: slotKey)
        AppRouter.shared.doneWithTakeScreen(slotKey: slotKey)
        return true
    }

    /// "Taken" pressed on the alarm or a notification, perhaps without opening MEDI. Records the dose and sets
    /// the reminders again; on a locked iPhone, where the saved medicines can't be opened, the dose waits in
    /// `PendingDoses` until it's unlocked.
    static func confirmOutsideApp(slotKey: String) async {
        guard DataProtection.isAvailable else {
            queueTaken(slotKey: slotKey)
            return
        }
        let context = AppModel.container.mainContext
        if markTaken(slotKey: slotKey, context: context) {
            await ReminderService.shared.rescheduleAll(context: context)
        }
    }

    /// Keeps a dose confirmed on a locked iPhone, and stops its alarm and backup reminders now. None of
    /// this opens the saved medicines.
    static func queueTaken(slotKey: String, at date: Date = Date(), defaults: UserDefaults = .standard) {
        PendingDoses.add(slotKey, takenAt: date, defaults: defaults)
        SnoozeStore.set(slotKey, until: nil)
        ReminderService.shared.cancelReminders(for: slotKey)
        AppRouter.shared.doneWithTakeScreen(slotKey: slotKey)
    }

    /// Records the doses confirmed while the iPhone was locked, at the time Taken was pressed. A dose that
    /// can't be saved stays waiting for the next try.
    static func applyPendingDoses(context: ModelContext, defaults: UserDefaults = .standard) {
        for (slotKey, takenAt) in PendingDoses.all(defaults: defaults).sorted(by: { $0.value < $1.value }) {
            if markTaken(slotKey: slotKey, takenAt: takenAt, context: context) {
                PendingDoses.remove(slotKey, defaults: defaults)
            }
        }
    }

    static func snooze(slotKey: String, until date: Date, context: ModelContext) {
        SnoozeStore.set(slotKey, until: date)
        Task { await ReminderService.shared.rescheduleAll(context: context) }
        AppRouter.shared.doneWithTakeScreen(slotKey: slotKey)
    }

    static func slot(for key: String, context: ModelContext) -> DoseSlot? {
        guard let (day, minutes) = Scheduler.parse(key: key) else { return nil }
        let meds = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        let slots = Scheduler.slots(on: day, meds: meds)
        if let exact = slots.first(where: { $0.minutes == minutes }) { return exact }
        // A test reminder at an unusual time: show that part of the day's meds.
        let part = DayPart.containing(minutes: minutes)
        let partMeds = slots.filter { $0.dayPart == part }.flatMap(\.meds)
        let chosen = partMeds.isEmpty ? Array(meds.prefix(2)) : partMeds
        return chosen.isEmpty ? nil : DoseSlot(day: day, minutes: minutes, meds: chosen)
    }
}

/// One-off tidy-ups of medicines saved by older versions of the app.
@MainActor
enum SavedDataFixes {
    /// Older versions added a "Finish the whole course" note to some labels. The note is no longer made,
    /// so take it off medicines that already have it.
    static func run(context: ModelContext) {
        let meds = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        var changed = false
        for med in meds where med.instructions.localizedCaseInsensitiveContains("finish the whole course") {
            med.instructions = med.instructions
                .components(separatedBy: " · ")
                .filter { $0.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare("Finish the whole course") != .orderedSame }
                .joined(separator: " · ")
            changed = true
        }
        if changed { context.saveOrReport(nil) }
    }
}
