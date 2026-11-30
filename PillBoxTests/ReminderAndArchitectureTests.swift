import Foundation
import UserNotifications
import XCTest
@testable import PillBox

@MainActor
final class ReminderPolicyTests: XCTestCase {
    func testReminderHorizonCoversAtLeastOneWeekWithoutReopeningTheApp() {
        XCTAssertGreaterThanOrEqual(ReminderService.scheduledDayOffsets.count, 7)
    }

    func testHorizonNoticeComesADayBeforeTheScheduleRunsOut() throws {
        let calendar = TestSupport.calendar
        let now = TestSupport.date(2026, 11, 23, hour: 21)
        let notice = ReminderService.horizonNoticeDate(now: now, calendar: calendar)
        let lastDay = try XCTUnwrap(calendar.date(byAdding: .day, value: ReminderService.scheduledDayOffsets.upperBound, to: now))

        XCTAssertGreaterThan(notice, now)
        XCTAssertEqual(calendar.dateComponents([.day], from: calendar.startOfDay(for: notice), to: calendar.startOfDay(for: lastDay)).day, 1)
        XCTAssertEqual(calendar.component(.hour, from: notice), 10)
    }

    /// Four dose times a day for the whole scheduled week, with every backup reminder, plus three bottles'
    /// expiration warnings: far more than iOS's 64, so the budget has to choose.
    private func busyWeek(alarmsAllowed: Bool) -> [NotificationBudget.Candidate] {
        let start = TestSupport.date(2026, 11, 23)
        var candidates: [NotificationBudget.Candidate] = []
        func add(_ kind: NotificationBudget.Kind, _ fire: Date) {
            let id = "\(kind)-\(candidates.count)"
            candidates.append(.init(kind: kind, fire: fire, request: UNNotificationRequest(identifier: id, content: UNNotificationContent(), trigger: nil)))
        }
        for day in ReminderService.scheduledDayOffsets {
            for minutes in [8 * 60, 13 * 60, 18 * 60, 22 * 60] {
                let doseTime = start.addingTimeInterval(Double(day * 24 * 60 + minutes) * 60)
                if !alarmsAllowed { add(.doseTime, doseTime) }
                for followUp in ReminderService.followUps {
                    add(.followUp, doseTime.addingTimeInterval(Double(followUp) * 60))
                }
            }
        }
        for bottle in 0..<3 {
            for daysBefore in [30, 14, 7, 0] {
                add(.expiry, start.addingTimeInterval(Double((40 + bottle * 10 - daysBefore) * 24 * 60 * 60)))
            }
        }
        add(.horizonNotice, start.addingTimeInterval(6.5 * 24 * 60 * 60))
        return candidates
    }

    func testCommonDosePlanFitsNotificationBudgetIncludingExpiryReserve() {
        for alarmsAllowed in [true, false] {
            let candidates = busyWeek(alarmsAllowed: alarmsAllowed)
            let chosen = NotificationBudget.choose(candidates, available: NotificationBudget.limit)
            let kinds = chosen.map(\.kind)
            let nearestDoseFollowUps = candidates.filter { $0.kind == .followUp }
                .sorted { $0.fire < $1.fire }
                .prefix(ReminderService.followUps.count)

            XCTAssertGreaterThan(candidates.count, NotificationBudget.limit)
            XCTAssertEqual(chosen.count, NotificationBudget.limit, "alarms allowed: \(alarmsAllowed)")
            XCTAssertEqual(kinds.filter { $0 == .horizonNotice }.count, 1)
            XCTAssertEqual(kinds.filter { $0 == .expiry }.count, NotificationBudget.expiryReserve)
            XCTAssertEqual(kinds.filter { $0 == .doseTime }.count, candidates.filter { $0.kind == .doseTime }.count,
                           "Without alarms, every dose time in the week needs its notification")
            let chosenIDs = Set(chosen.map(\.request.identifier))
            XCTAssertTrue(nearestDoseFollowUps.allSatisfy { chosenIDs.contains($0.request.identifier) },
                          "The next dose keeps all its backup reminders")
            XCTAssertEqual(chosen.map(\.fire), chosen.map(\.fire).sorted())
        }
    }

    func testNotificationBudgetLeavesRoomForRemindersAlreadyPending() {
        let candidates = busyWeek(alarmsAllowed: true)

        XCTAssertEqual(NotificationBudget.choose(candidates, available: NotificationBudget.limit - 9).count, 55)
        XCTAssertTrue(NotificationBudget.choose(candidates, available: -3).isEmpty)
    }
}

final class ArchitectureContractTests: XCTestCase {
    private var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func contents(_ relativePath: String) throws -> String {
        try String(contentsOf: repositoryRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    private func section(in source: String, from startMarker: String, to endMarker: String) throws -> String {
        let start = try XCTUnwrap(source.range(of: startMarker)?.lowerBound)
        let end = try XCTUnwrap(source.range(of: endMarker, range: start..<source.endIndex)?.lowerBound)
        return String(source[start..<end])
    }

    func testScannerSurfacesPhotoImportOCRAndCameraErrors() throws {
        let source = try contents("PillBox/Views/AddMedFlow.swift")

        XCTAssertFalse(source.contains("try? await item.loadTransferable"))
        XCTAssertFalse(source.contains("try? await LabelReader.readLines"))
        XCTAssertFalse(source.contains("try? scanner.startScanning()"))
    }

    func testCriticalNotificationSoundOnlyWithRequiredAuthorizationAndEntitlement() throws {
        let reminders = try contents("PillBox/Services/ReminderService.swift")
        let project = try contents("PillBox.xcodeproj/project.pbxproj")
        let usesCriticalSound = reminders.contains(".defaultCritical") || reminders.contains("criticalSoundNamed")
        let entitled = reminders.contains(".criticalAlert")
            && project.contains("com.apple.developer.usernotifications.critical-alerts")

        XCTAssertTrue(!usesCriticalSound || entitled,
                      "A critical sound needs critical-alert authorization and Apple's Critical Alerts entitlement")
    }

    func testProjectContainsWatchApplicationTarget() throws {
        knownIssue(2, "the project currently contains only an iPhone application target")
        let project = try contents("PillBox.xcodeproj/project.pbxproj")

        XCTAssertTrue(
            project.contains("com.apple.product-type.application.watchapp") || project.contains("watchOS"),
            "Smartwatch integration requires a watchOS target, not only mirrored AlarmKit presentation"
        )
    }

    func testInfoMedicationDeletionUsesSharedPastMedicationWorkflow() throws {
        let source = try contents("PillBox/Views/MedicationDetailView.swift")

        XCTAssertTrue(source.contains("HealthProfile.recordStopped(med)"))
    }

    func testDoseConfirmationDoesNotClearRemindersAfterAnIgnoredSaveFailure() throws {
        let appModel = try contents("PillBox/Services/AppModel.swift")
        let action = try section(
            in: appModel,
            from: "static func markTaken",
            to: "static func snooze"
        )

        XCTAssertFalse(action.contains("try?"), "Dose confirmation must propagate persistence errors")
        let save = try XCTUnwrap(action.range(of: "context.save"))
        let cancel = try XCTUnwrap(action.range(of: "cancelReminders"))
        XCTAssertLessThan(save.lowerBound, cancel.lowerBound, "Reminders may be cleared only after a durable save")
    }

    func testEveryScannedLabelImageCanBeRetainedWithItsBottle() throws {
        knownIssue(21, "live scans retain no still and multi-photo scans persist only one image")
        let models = try contents("PillBox/Models/Models.swift")
        let addFlow = try contents("PillBox/Views/AddMedFlow.swift")

        XCTAssertTrue(models.contains("labelImages: [Data]"), "A bottle needs storage for every captured label image")
        XCTAssertTrue(
            addFlow.contains("static func save(_ draft: MedDraft, images:"),
            "The save boundary must receive the complete image collection"
        )
    }

    func testPrescriberNotificationPreferencesControlAlertOffers() throws {
        knownIssue(22, "the prescriber notification toggles are currently never read by alert logic")
        let alerts = try contents("PillBox/Views/AlertsView.swift")
        let reminders = try contents("PillBox/Services/ReminderService.swift")
        let consumers = alerts + reminders

        XCTAssertTrue(consumers.contains("notifyWhenExpiring"))
        XCTAssertTrue(consumers.contains("notifyWhenLow"))
    }

    func testProductionPersistenceDoesNotIgnoreContextSaveErrors() throws {
        let enumerator = FileManager.default.enumerator(
            at: repositoryRoot.appendingPathComponent("PillBox"),
            includingPropertiesForKeys: nil
        )
        let swiftFiles = (enumerator?.allObjects as? [URL] ?? []).filter { $0.pathExtension == "swift" }
        let offenders = try swiftFiles.compactMap { file -> String? in
            let source = try String(contentsOf: file, encoding: .utf8)
            return source.contains("try? context.save()") ? file.lastPathComponent : nil
        }

        XCTAssertTrue(offenders.isEmpty, "Ignored save errors in: \(offenders.sorted().joined(separator: ", "))")
    }

    func testDatabaseInitializationHasARecoverableFailurePath() throws {
        let appModel = try contents("PillBox/Services/AppModel.swift")

        XCTAssertFalse(appModel.contains("fatalError("))
    }

    func testHealthDataAndLockScreenContentHavePrivacyControls() throws {
        let info = try contents("PillBox/Views/InfoView.swift")
        let settings = try contents("PillBox/Views/SettingsView.swift")
        let reminders = try contents("PillBox/Services/ReminderService.swift")

        XCTAssertFalse(info.contains("UserDefaults.standard"), "Sensitive profile fields need an explicitly protected store")
        let privacyKeyCandidates = ["hideMedicationNames", "showMedicationNames", "redactMedicationNames"]
        XCTAssertTrue(
            privacyKeyCandidates.contains { settings.contains($0) && reminders.contains($0) },
            "A Settings privacy preference must control medication names in notification bodies"
        )
    }

    func testMedicationSavingHasOneProductionImplementation() throws {
        knownIssue(32, "MedicationFormView.save and MedSaver.save duplicate bottle persistence")
        let legacyForm = try contents("PillBox/Views/MedicationFormView.swift")
        let addFlow = try contents("PillBox/Views/AddMedFlow.swift")
        let saveImplementations = [legacyForm, addFlow].filter { $0.contains("context.insert(bottle)") }

        XCTAssertLessThanOrEqual(saveImplementations.count, 1)
    }

    func testBrandNameIsConsistentInBundleAndCameraPermissionCopy() throws {
        let project = try contents("PillBox.xcodeproj/project.pbxproj")

        XCTAssertTrue(project.contains("INFOPLIST_KEY_CFBundleDisplayName = MEDI;"))
        XCTAssertFalse(project.contains("PillBox uses the camera"))
    }

    func testProjectIncludesAnAutomatedUnitTestTarget() throws {
        let project = try contents("PillBox.xcodeproj/project.pbxproj")

        XCTAssertTrue(project.contains("com.apple.product-type.bundle.unit-test"))
        XCTAssertTrue(project.contains("PillBoxTests.xctest"))
    }
}
