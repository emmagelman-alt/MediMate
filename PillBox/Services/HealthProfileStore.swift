import Foundation
import os

/// The person's own health details for the Profile tab. Kept on the phone only.
/// (The name stays in `patientName`, which Settings and the refill message also use.)
struct HealthProfile: Codable, Equatable {
    struct Item: Codable, Hashable, Identifiable {
        var id = UUID()
        var title = ""
        var detail = ""
    }

    var birthDate: Date?
    var insurancePlan = ""
    var insuranceDetail = ""
    var memberID = ""
    var conditions: [Item] = []
    var allergies: [Item] = []
    var pastMeds: [Item] = []

    /// A deleted medication moves to "Past medications".
    @MainActor
    static func recordStopped(_ med: Medication, on date: Date = Date()) {
        var profile = HealthProfileStore.shared.profile
        profile.pastMeds.removeAll { $0.title == med.displayName }
        profile.pastMeds.insert(Item(title: med.displayName,
                                     detail: "Stopped " + date.formatted(.dateTime.month(.wide).year())), at: 0)
        HealthProfileStore.shared.save(profile)
    }
}

/// Keeps the health profile in a file in MEDI's own storage with iOS Data Protection, so it's encrypted
/// whenever the iPhone is locked. (UserDefaults has no such protection.)
@MainActor
@Observable
final class HealthProfileStore {
    static let shared = HealthProfileStore()

    private(set) var profile: HealthProfile

    /// Where older versions kept the profile.
    private static let legacyKey = "healthProfile"
    private static let log = Logger(subsystem: "com.emmagelman.PillBox", category: "storage")

    private static var fileURL: URL {
        URL.applicationSupportDirectory.appending(path: "HealthProfile.json")
    }

    private init() {
        if let data = try? Data(contentsOf: Self.fileURL),
           let saved = try? JSONDecoder().decode(HealthProfile.self, from: data) {
            profile = saved
        } else if let data = UserDefaults.standard.data(forKey: Self.legacyKey),
                  let old = try? JSONDecoder().decode(HealthProfile.self, from: data) {
            // Move a profile saved by an older version into the protected file.
            profile = old
            if write(old) { UserDefaults.standard.removeObject(forKey: Self.legacyKey) }
        } else {
            profile = HealthProfile()
        }
    }

    func save(_ newProfile: HealthProfile) {
        profile = newProfile
        if !write(newProfile) {
            AppRouter.shared.saveError = "MEDI couldn't save your health details. Try again."
        }
    }

    /// Removes the profile (Settings, "Erase everything").
    func erase() {
        profile = HealthProfile()
        try? FileManager.default.removeItem(at: Self.fileURL)
        UserDefaults.standard.removeObject(forKey: Self.legacyKey)
    }

    @discardableResult
    private func write(_ profile: HealthProfile) -> Bool {
        do {
            try FileManager.default.createDirectory(at: URL.applicationSupportDirectory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(profile)
            try data.write(to: Self.fileURL, options: [.atomic, .completeFileProtection])
            return true
        } catch {
            Self.log.error("Couldn't save the health profile: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }
}
