import AlarmKit
import AppIntents
import CryptoKit
import Foundation
import os
import SwiftData
import SwiftUI
import UserNotifications

struct DoseAlarmMetadata: AlarmMetadata {
    var slotKey: String
}

/// Schedules the reminders:
/// - an AlarmKit alarm at each dose time (fills the Lock Screen, rings through Silent, shows on Apple Watch)
/// - backup notifications every few minutes afterwards until the dose is confirmed
/// - expiration warnings 30, 14 and 7 days before, and on the day
@MainActor
final class ReminderService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = ReminderService()

    static let doseCategory = "DOSE"
    static let takenAction = "TAKEN"
    static let snoozeAction = "SNOOZE"
    /// Minutes after the dose time when backup reminders repeat.
    static let followUps = [5, 10, 15, 20, 30, 45, 60, 90]
    /// Days scheduled ahead on each refresh: today and the next 7 days. The schedule is set again whenever
    /// MEDI opens or a dose is confirmed (including from the alarm's Taken button), so it only runs out if
    /// neither happens for a week, and a notice asks the person to open MEDI the day before it does.
    static let scheduledDayOffsets = 0...7

    /// When the "open MEDI to keep your reminders" notice fires: 10 AM on the second-to-last scheduled
    /// day, so there's still a day of alarms left after it.
    static func horizonNoticeDate(now: Date, calendar: Calendar = .current) -> Date {
        let day = calendar.date(byAdding: .day, value: scheduledDayOffsets.upperBound - 1, to: now) ?? now
        return ClockText.date(day, minutes: 10 * 60, calendar: calendar)
    }

    var alarmsAllowed: Bool { AlarmManager.shared.authorizationState == .authorized }

    /// Which dose each alarm scheduled since launch belongs to, so a ringing alarm can be matched to its dose.
    private var alarmSlots: [UUID: String] = [:]
    /// The reschedule in progress, if any.
    private var rescheduling: Task<Void, Never>?

    private static let log = Logger(subsystem: "com.emmagelman.medi", category: "reminders")

    func configure() {
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let taken = UNNotificationAction(identifier: Self.takenAction, title: "I took them", options: [])
        let snooze = UNNotificationAction(identifier: Self.snoozeAction, title: "Snooze…", options: [.foreground])
        let category = UNNotificationCategory(identifier: Self.doseCategory, actions: [taken, snooze], intentIdentifiers: [], options: [.customDismissAction])
        center.setNotificationCategories([category])
    }

    func requestPermissions() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
        if AlarmManager.shared.authorizationState == .notDetermined {
            _ = try? await AlarmManager.shared.requestAuthorization()
        }
    }

    // MARK: - Scheduling

    /// Clears the dose alarms and notifications and sets them again from the current meds, doses taken and
    /// snoozes. Runs one at a time: a new request waits for the one in progress, so two runs never clear and
    /// set alarms over each other.
    func rescheduleAll(context: ModelContext) async {
        let previous = rescheduling
        let run = Task {
            await previous?.value
            await self.rescheduleNow(context: context)
        }
        rescheduling = run
        await run.value
    }

    private func rescheduleNow(context: ModelContext) async {
        // Without the saved medicines, leave every alarm as it is rather than clear them.
        guard AppModel.storeError == nil, DataProtection.isAvailable else { return }
        // Doses confirmed on a locked iPhone are recorded first, so their reminders aren't set again.
        DoseActions.applyPendingDoses(context: context)
        let meds: [Medication]
        let logs: [DoseLog]
        do {
            meds = try context.fetch(FetchDescriptor<Medication>())
            logs = try context.fetch(FetchDescriptor<DoseLog>())
        } catch {
            Self.log.error("Couldn't read medicines to set reminders: \(error.localizedDescription, privacy: .public)")
            return
        }
        let now = Date()
        let center = UNUserNotificationCenter.current()

        // The test reminder isn't at a regular dose time, so the dose loop below never reaches it.
        let testKey = UserDefaults.standard.string(forKey: "testSlotKey")
        let testTaken = testKey.map { key in logs.contains { $0.slotKey == key } } ?? false
        let testSnooze = testTaken ? nil : testKey.flatMap(SnoozeStore.until)
        // A snoozed test reminder is set again for the snooze time, like any dose.
        let testSnoozedUntil = testSnooze.flatMap { $0 > now ? $0 : nil }
        // Otherwise it's left alone for 15 minutes after it last rang: its alarm and backups are already set.
        let lastTestRing = [UserDefaults.standard.object(forKey: "testFireDate") as? Date, testSnooze].compactMap { $0 }.max()
        let testPending = !testTaken && testSnoozedUntil == nil
            && (lastTestRing.map { $0 > now.addingTimeInterval(-15 * 60) } ?? false)
        let keepID = testPending ? testKey.map(Self.alarmID) : nil

        // Clear what we scheduled before. Alarms ringing right now are handled dose by dose below.
        let alarms = (try? AlarmManager.shared.alarms) ?? []
        let ringing = Set(alarms.filter { $0.state == .alerting }.map(\.id))
        for alarm in alarms where alarm.id != keepID && !ringing.contains(alarm.id) {
            try? AlarmManager.shared.cancel(id: alarm.id)
        }
        let pending = await center.pendingNotificationRequests()
        let toRemove = pending.map(\.identifier).filter { id in
            if testPending, let testKey, id.hasPrefix("dose-\(testKey)-") { return false }
            return Self.ownedPrefixes.contains { id.hasPrefix($0) }
        }
        center.removePendingNotificationRequests(withIdentifiers: toRemove)

        // Alarms for every dose in the next week. Notifications are collected first and added at the end,
        // within iOS's limit.
        var notifications: [NotificationBudget.Candidate] = []
        var doseKeys: Set<String> = []
        for offset in Self.scheduledDayOffsets {
            let day = Calendar.current.date(byAdding: .day, value: offset, to: now)!
            for slot in Scheduler.slots(on: day, meds: meds) {
                doseKeys.insert(slot.key)
                let fireDate: Date
                var snoozed = false
                switch Scheduler.status(of: slot, logs: logs, now: now) {
                case .taken, .missed: continue
                case .snoozed(let until): fireDate = until; snoozed = true
                case .due: fireDate = now.addingTimeInterval(60)
                case .upcoming: fireDate = slot.date
                }
                await scheduleAlarm(slot, at: fireDate, snoozed: snoozed, ringing: ringing)
                notifications += doseNotifications(for: slot, at: fireDate, now: now)
            }
        }
        if let testKey, let testSnoozedUntil, !doseKeys.contains(testKey),
           let slot = DoseActions.slot(for: testKey, context: context) {
            await scheduleAlarm(slot, at: testSnoozedUntil, snoozed: true, ringing: ringing)
            notifications += doseNotifications(for: slot, at: testSnoozedUntil, now: now)
        }
        notifications += expiryWarnings(meds: meds, now: now)
        if !doseKeys.isEmpty { notifications.append(horizonNotice(now: now)) }

        // The test reminder's notifications, when they were left in place, use part of the limit.
        let stillPending = pending.count - toRemove.count
        for candidate in NotificationBudget.choose(notifications, available: NotificationBudget.limit - stillPending) {
            try? await center.add(candidate.request)
        }
    }

    /// Settings > Privacy: leave medicine names out of notifications, which can show on the Lock Screen.
    static let hideMedicationNamesKey = "hideMedicationNames"
    static var hidesMedicationNames: Bool { UserDefaults.standard.bool(forKey: hideMedicationNamesKey) }

    /// Identifier prefixes of the notifications MEDI schedules, which a refresh clears and sets again.
    static let ownedPrefixes = ["dose-", "exp-", "low-", "horizon"]

    /// Sets one dose's alarm. An alarm that's ringing right now keeps ringing, unless the dose has just
    /// been snoozed: then it's stopped and set again for the snooze time.
    private func scheduleAlarm(_ slot: DoseSlot, at date: Date, snoozed: Bool, ringing: Set<UUID>) async {
        let id = Self.alarmID(slot.key)
        alarmSlots[id] = slot.key
        let isRinging = ringing.contains(id)
        if isRinging && snoozed {
            try? AlarmManager.shared.stop(id: id)
            try? AlarmManager.shared.cancel(id: id)
        }
        if !isRinging || snoozed { await scheduleAlarm(for: slot, at: date) }
    }

    /// The notice that the schedule is about to run out. It never names medicines.
    private func horizonNotice(now: Date) -> NotificationBudget.Candidate {
        let fire = Self.horizonNoticeDate(now: now)
        let content = UNMutableNotificationContent()
        content.title = "Keep your MEDI reminders on"
        content.body = "Your medication alarms are set through tomorrow. Open MEDI so they keep coming after that."
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        let request = UNNotificationRequest(identifier: "horizon", content: content,
                                            trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
        return .init(kind: .horizonNotice, fire: fire, request: request)
    }

    func scheduleAlarm(for slot: DoseSlot, at date: Date) async {
        guard alarmsAllowed else { return }
        let title = "\(slot.title) · \(slot.timeText)"
        let takenButton = AlarmButton(text: "Taken", textColor: .white, systemImageName: "checkmark.circle.fill")
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title),
                                            secondaryButton: takenButton, secondaryButtonBehavior: .custom)
        } else {
            alert = AlarmPresentation.Alert(title: LocalizedStringResource(stringLiteral: title),
                                            stopButton: AlarmButton(text: "Open", textColor: .white, systemImageName: "pills.fill"),
                                            secondaryButton: takenButton, secondaryButtonBehavior: .custom)
        }
        let attributes = AlarmAttributes(
            presentation: AlarmPresentation(alert: alert),
            metadata: DoseAlarmMetadata(slotKey: slot.key),
            tintColor: slot.dayPart.color
        )
        let config = AlarmManager.AlarmConfiguration.alarm(
            schedule: .fixed(date),
            attributes: attributes,
            stopIntent: OpenDoseIntent(slotKey: slot.key),
            secondaryIntent: TakenIntent(slotKey: slot.key),
            sound: .default
        )
        let id = Self.alarmID(slot.key)
        let time = date.formatted(date: .abbreviated, time: .standard)
        alarmSlots[id] = slot.key
        do {
            _ = try await AlarmManager.shared.schedule(id: id, configuration: config)
        } catch {
            // This dose's earlier alarm may still be on its way out (just stopped or cancelled), and the new
            // one uses the same ID. Clear it and try once more instead of silently going without an alarm.
            Self.log.error("Alarm for \(slot.key, privacy: .public) at \(time, privacy: .public) failed, retrying: \(error.localizedDescription, privacy: .public)")
            try? AlarmManager.shared.stop(id: id)
            try? AlarmManager.shared.cancel(id: id)
            try? await Task.sleep(for: .milliseconds(300))
            do {
                _ = try await AlarmManager.shared.schedule(id: id, configuration: config)
            } catch {
                Self.log.error("Alarm for \(slot.key, privacy: .public) at \(time, privacy: .public) failed again: \(error.localizedDescription, privacy: .public)")
                return
            }
        }
        Self.log.info("Alarm set for \(slot.key, privacy: .public) at \(time, privacy: .public)")
    }

    // MARK: - Ringing alarms

    /// iOS draws a ringing alarm itself: full screen on the Lock Screen, but only a banner at the top when
    /// the phone is unlocked, and apps can't change that. So whenever MEDI is open (including right after
    /// someone taps that banner), it covers its own screen with the full-screen "Time for your meds" page
    /// the moment an alarm starts ringing, instead of waiting for the next check.
    func watchRingingAlarms() async {
        for await alarms in AlarmManager.shared.alarmUpdates {
            let router = AppRouter.shared
            for alarm in alarms where alarm.state == .alerting {
                guard let key = slotKey(forAlarm: alarm.id) else { continue }
                // An alarm that was just snoozed can still show as ringing for a moment before it's stopped.
                if let until = SnoozeStore.until(key), until.timeIntervalSinceNow > 5 { continue }
                if router.activeSlotKey == nil || router.activeSlotKey == key {
                    router.openTakeScreen(slotKey: key)
                }
                break
            }
        }
    }

    private func slotKey(forAlarm id: UUID) -> String? {
        if let key = alarmSlots[id] { return key }
        // The test reminder is kept across launches without being scheduled again.
        if let test = UserDefaults.standard.string(forKey: "testSlotKey"), Self.alarmID(test) == id { return test }
        return nil
    }

    /// Adds one dose's notifications straight away (the test reminder, which is only a few).
    func scheduleNotifications(for slot: DoseSlot, at date: Date) {
        let center = UNUserNotificationCenter.current()
        for candidate in doseNotifications(for: slot, at: date, now: Date()) {
            center.add(candidate.request)
        }
    }

    /// One dose's notifications: one at the dose time when alarms are off, then backup reminders every
    /// few minutes until it's confirmed.
    func doseNotifications(for slot: DoseSlot, at date: Date, now: Date) -> [NotificationBudget.Candidate] {
        let names = slot.meds.map(\.displayName).joined(separator: ", ")
        let offsets = (alarmsAllowed ? [] : [0]) + Self.followUps
        return offsets.compactMap { minutes in
            let fire = date.addingTimeInterval(Double(minutes) * 60)
            guard fire > now else { return nil }
            let content = UNMutableNotificationContent()
            content.title = minutes == 0 ? "Time for your \(slot.title.lowercased())" : "Still waiting: \(slot.title.lowercased())"
            content.body = Self.hidesMedicationNames ? "Tap to confirm you took them." : "\(names). Tap to confirm you took them."
            // The standard sound: a critical alert would need Apple's Critical Alerts entitlement. The alarm
            // itself already rings through Silent and Focus.
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            content.categoryIdentifier = Self.doseCategory
            content.threadIdentifier = slot.key
            content.userInfo = ["slotKey": slot.key]
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fire)
            let request = UNNotificationRequest(identifier: "dose-\(slot.key)-\(minutes)", content: content,
                                                trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            return .init(kind: minutes == 0 ? .doseTime : .followUp, fire: fire, request: request)
        }
    }

    func cancelReminders(for slotKey: String) {
        try? AlarmManager.shared.cancel(id: Self.alarmID(slotKey))
        try? AlarmManager.shared.stop(id: Self.alarmID(slotKey))
        let ids = ([0] + Self.followUps).map { "dose-\(slotKey)-\($0)" }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids)
    }

    private func expiryWarnings(meds: [Medication], now: Date) -> [NotificationBudget.Candidate] {
        var requests: [NotificationBudget.Candidate] = []
        for med in meds {
            for bottle in med.activeBottles {
                guard let exp = bottle.expirationDate else { continue }
                for daysBefore in [30, 14, 7, 0] {
                    guard let day = Calendar.current.date(byAdding: .day, value: -daysBefore, to: exp) else { continue }
                    let fire = ClockText.date(day, minutes: 9 * 60)
                    guard fire > now else { continue }
                    let content = UNMutableNotificationContent()
                    let hide = Self.hidesMedicationNames
                    let what = hide ? "A medicine" : med.displayName
                    content.title = daysBefore == 0 ? "\(what) expires today" : "\(what) expires in \(daysBefore == 30 ? "1 month" : daysBefore == 14 ? "2 weeks" : "1 week")"
                    content.body = daysBefore == 0
                        ? "Don't take pills from this bottle after today. Scan the label of your new bottle in MEDI."
                        : hide ? "Open MEDI to see which one and plan a refill."
                        : "Plan a refill. Rx #\(bottle.rxNumber.isEmpty ? "—" : bottle.rxNumber)."
                    content.sound = .default
                    let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                    let request = UNNotificationRequest(identifier: "exp-\(bottle.id.uuidString)-\(daysBefore)", content: content,
                                                        trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
                    requests.append(.init(kind: .expiry, fire: fire, request: request))
                }
            }
        }
        return requests
    }

    /// A test reminder for demos: fires in `seconds`.
    func scheduleTest(context: ModelContext, inSeconds seconds: Double = 60) async {
        let meds = (try? context.fetch(FetchDescriptor<Medication>())) ?? []
        let now = Date().addingTimeInterval(seconds)
        let minutes = ClockText.minutes(of: now)
        let part = DayPart.containing(minutes: minutes)
        let partMeds = Scheduler.slots(on: now, meds: meds).filter { $0.dayPart == part }.flatMap(\.meds)
        let slot = DoseSlot(day: Calendar.current.startOfDay(for: now), minutes: minutes,
                            meds: partMeds.isEmpty ? Array(meds.prefix(2)) : partMeds)
        UserDefaults.standard.set(slot.key, forKey: "testSlotKey")
        UserDefaults.standard.set(now, forKey: "testFireDate")
        await scheduleAlarm(for: slot, at: now)
        scheduleNotifications(for: slot, at: now)
    }

    static func alarmID(_ slotKey: String) -> UUID {
        let digest = Insecure.MD5.hash(data: Data(slotKey.utf8))
        var bytes = Array(digest)
        bytes[6] = (bytes[6] & 0x0F) | 0x30
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }

    // MARK: - Notification delegate

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let key = notification.request.content.userInfo["slotKey"] as? String
        if let key {
            // The app is open: cover the screen with the "Take your meds" screen instead of a small banner.
            await MainActor.run { AppRouter.shared.openTakeScreen(slotKey: key) }
            return [.sound]
        }
        return [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard let key = response.notification.request.content.userInfo["slotKey"] as? String else { return }
        switch response.actionIdentifier {
        case ReminderService.takenAction:
            // "I took them" records the dose without opening MEDI or unlocking the iPhone, like the alarm's
            // Taken button. It's awaited here: iOS can suspend MEDI as soon as this method returns, so a dose
            // saved in a separate task might never be recorded.
            await DoseActions.confirmOutsideApp(slotKey: key)
        case ReminderService.snoozeAction:
            await MainActor.run { AppRouter.shared.openTakeScreen(slotKey: key, snooze: true) }
        default:
            // Tapping or dismissing the notification brings up the confirm screen; it can't be skipped.
            await MainActor.run { AppRouter.shared.openTakeScreen(slotKey: key) }
        }
    }
}

// MARK: - Alarm buttons

/// "Taken" button on the alarm: records the dose without opening the app.
struct TakenIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Mark meds as taken"
    static var openAppWhenRun = false

    @Parameter(title: "Dose") var slotKey: String

    init() {}
    init(slotKey: String) { self.slotKey = slotKey }

    @MainActor
    func perform() async throws -> some IntentResult {
        // Confirming from the alarm also sets the next week of reminders again, so they keep going for
        // someone who mostly confirms from the Lock Screen without opening MEDI. On a locked iPhone the
        // dose is recorded once it's unlocked.
        await DoseActions.confirmOutsideApp(slotKey: slotKey)
        return .result()
    }
}

/// Sliding to stop the alarm opens the app on the confirm screen, which can't be closed until the dose
/// is confirmed (or snoozed). On a locked phone iOS asks for Face ID first; if the person doesn't unlock,
/// the screen is waiting the next time the app opens, and backup reminders keep coming until they confirm.
struct OpenDoseIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Open dose confirmation"
    static var openAppWhenRun = true

    @Parameter(title: "Dose") var slotKey: String

    init() {}
    init(slotKey: String) { self.slotKey = slotKey }

    @MainActor
    func perform() async throws -> some IntentResult {
        AppRouter.shared.openTakeScreen(slotKey: slotKey)
        return .result()
    }
}
