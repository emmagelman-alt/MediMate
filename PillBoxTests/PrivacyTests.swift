import SwiftData
import XCTest
@testable import PillBox

/// Data Protection for saved medicines, the name kept with the health profile, and the MEDI lock.
@MainActor
final class PrivacyTests: XCTestCase {
    private let suiteName = "MEDIPrivacyTests"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    // MARK: Saved medicines

    func testTakenOnALockedPhoneIsRecordedOnceUnlockedAtTheTimeItWasPressed() throws {
        let container = try TestSupport.inMemoryContainer()
        let context = container.mainContext
        let day = Calendar.current.startOfDay(for: Date())
        let medication = Medication(name: "Lisinopril", strength: "10 mg")
        medication.customTimes = [8 * 60]
        medication.pillsPerDose = 1
        let bottle = Bottle()
        bottle.quantity = 30
        bottle.pillsRemaining = 30
        bottle.medication = medication
        context.insert(medication)
        context.insert(bottle)
        try context.save()
        let key = Scheduler.key(day: day, minutes: 8 * 60)
        let pressed = day.addingTimeInterval(8 * 3600 + 5 * 60)

        // Locked: only the dose time and when Taken was pressed are kept, and nothing is saved yet.
        DoseActions.queueTaken(slotKey: key, at: pressed, defaults: defaults)
        DoseActions.queueTaken(slotKey: key, at: pressed.addingTimeInterval(60), defaults: defaults)
        XCTAssertEqual(PendingDoses.all(defaults: defaults), [key: pressed])
        XCTAssertTrue(try context.fetch(FetchDescriptor<DoseLog>()).isEmpty)

        // Unlocked: the dose is recorded once, at the time it was confirmed.
        DoseActions.applyPendingDoses(context: context, defaults: defaults)
        DoseActions.applyPendingDoses(context: context, defaults: defaults)
        let logs = try context.fetch(FetchDescriptor<DoseLog>())
        XCTAssertEqual(logs.count, 1)
        XCTAssertEqual(logs.first?.slotKey, key)
        XCTAssertEqual(logs.first?.takenAt, pressed)
        XCTAssertEqual(bottle.pillsRemaining, 29)
        XCTAssertTrue(PendingDoses.all(defaults: defaults).isEmpty)
    }

    func testNotificationTakenButtonWaitsUntilTheDoseIsSaved() throws {
        let source = try String(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appending(path: "PillBox/Services/ReminderService.swift"), encoding: .utf8)
        let start = try XCTUnwrap(source.range(of: "case ReminderService.takenAction:"))
        let end = try XCTUnwrap(source.range(of: "case ReminderService.snoozeAction:", range: start.upperBound..<source.endIndex))
        let takenCase = source[start.upperBound..<end.lowerBound]
        XCTAssertTrue(takenCase.contains("await DoseActions.confirmOutsideApp(slotKey: key)"))
        XCTAssertFalse(takenCase.contains("Task {"), "A separate task can be cut off when iOS suspends MEDI")
    }

    func testProtectionReachesTheHiddenLabelPhotoFolder() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "MEDIProtection-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let photos = folder.appending(path: ".default_SUPPORT/_EXTERNAL_DATA")
        try FileManager.default.createDirectory(at: photos, withIntermediateDirectories: true)
        try Data("db".utf8).write(to: folder.appending(path: "default.store"))
        try Data("jpg".utf8).write(to: photos.appending(path: "label-photo"))

        let names = Set(DataProtection.storedItems(in: folder).map(\.lastPathComponent))
        XCTAssertTrue(names.isSuperset(of: ["default.store", ".default_SUPPORT", "_EXTERNAL_DATA", "label-photo"]))
        // Runs without throwing on files SwiftData has open or that were just written.
        DataProtection.protectStoredFiles(in: folder)
    }

    // MARK: Name

    func testProfileSavedBeforeTheNameMovedStillOpens() throws {
        let old = #"{"insurancePlan":"Medicare","insuranceDetail":"","memberID":"1EG4","conditions":[],"allergies":[],"pastMeds":[]}"#
        let profile = try JSONDecoder().decode(HealthProfile.self, from: Data(old.utf8))
        XCTAssertEqual(profile.insurancePlan, "Medicare")
        XCTAssertEqual(profile.memberID, "1EG4")
        XCTAssertEqual(profile.name, "")
    }

    func testNameMovesOutOfUserDefaultsWithoutReplacingOneAlreadySaved() {
        defaults.set(" Jordan Rivera ", forKey: HealthProfileStore.legacyNameKey)
        var empty = HealthProfile()
        XCTAssertTrue(HealthProfileStore.adoptLegacyName(into: &empty, defaults: defaults))
        XCTAssertEqual(empty.name, "Jordan Rivera")

        var named = HealthProfile(name: "Jordan R.")
        XCTAssertTrue(HealthProfileStore.adoptLegacyName(into: &named, defaults: defaults))
        XCTAssertEqual(named.name, "Jordan R.")

        defaults.removeObject(forKey: HealthProfileStore.legacyNameKey)
        XCTAssertFalse(HealthProfileStore.adoptLegacyName(into: &named, defaults: defaults))
    }

    func testOnlyTheProfileStoreMentionsTheOldNameKey() throws {
        let appFolder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "PillBox")
        let files = DataProtection.storedItems(in: appFolder).filter { $0.pathExtension == "swift" }
        XCTAssertFalse(files.isEmpty)
        let offenders = try files.compactMap { file -> String? in
            let source = try String(contentsOf: file, encoding: .utf8)
            return source.contains("\"patientName\"") && file.lastPathComponent != "HealthProfileStore.swift"
                ? file.lastPathComponent : nil
        }
        XCTAssertEqual(offenders, [], "The name belongs in the protected health profile, not UserDefaults")
    }

    // MARK: MEDI lock

    func testFaceIDPermissionTextIsInTheApp() {
        let text = Bundle.main.object(forInfoDictionaryKey: "NSFaceIDUsageDescription") as? String
        XCTAssertEqual(text?.isEmpty, false)
    }

    func testLockOnlyLocksWhenTurnedOn() async {
        let lock = AppLock(defaults: defaults, canAuthenticate: { true }, authenticate: { _ in true }, showsCover: false)
        XCTAssertFalse(lock.isLocked)
        lock.appWentToBackground()
        XCTAssertFalse(lock.isLocked)

        _ = await lock.setEnabled(true)
        XCTAssertTrue(lock.isEnabled)
        XCTAssertTrue(defaults.bool(forKey: AppLock.enabledKey))
        lock.appWentToBackground()
        XCTAssertTrue(lock.isLocked)
        await lock.appBecameActive()
        XCTAssertFalse(lock.isLocked)

        // A fresh launch with the lock on starts locked.
        let relaunched = AppLock(defaults: defaults, canAuthenticate: { true }, authenticate: { _ in true }, showsCover: false)
        XCTAssertTrue(relaunched.isLocked)
    }

    func testCancelledFaceIDKeepsMEDILockedAndDoesNotAskAgainByItself() async {
        defaults.set(true, forKey: AppLock.enabledKey)
        var asked = 0
        var succeed = false
        let lock = AppLock(defaults: defaults, canAuthenticate: { true },
                           authenticate: { _ in asked += 1; return succeed }, showsCover: false)

        await lock.appBecameActive()
        await lock.appBecameActive()
        XCTAssertTrue(lock.isLocked)
        XCTAssertEqual(asked, 1)

        succeed = true
        let unlocked = await lock.unlock()
        XCTAssertTrue(unlocked)
        XCTAssertFalse(lock.isLocked)
    }

    func testLockCanOnlyBeTurnedOnWithAPasscodeAndASuccessfulCheck() async {
        let noPasscode = AppLock(defaults: defaults, canAuthenticate: { false }, authenticate: { _ in true }, showsCover: false)
        let message = await noPasscode.setEnabled(true)
        XCTAssertNotNil(message)
        XCTAssertFalse(noPasscode.isEnabled)

        let cancelled = AppLock(defaults: defaults, canAuthenticate: { true }, authenticate: { _ in false }, showsCover: false)
        let cancelMessage = await cancelled.setEnabled(true)
        XCTAssertNil(cancelMessage)
        XCTAssertFalse(cancelled.isEnabled)
        XCTAssertFalse(defaults.bool(forKey: AppLock.enabledKey))
    }
}
