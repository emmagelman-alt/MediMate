import Foundation
import os

/// The person's own health details for the Profile tab, including their name. Kept on the phone only.
struct HealthProfile: Codable, Equatable {
    struct Item: Codable, Hashable, Identifiable {
        var id = UUID()
        var title = ""
        var detail = ""
    }

    /// Shown on the Profile tab and signed on refill requests.
    var name = ""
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

extension HealthProfile {
    /// Reads every field only if it's there, so files saved before a field was added still open.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        birthDate = try c.decodeIfPresent(Date.self, forKey: .birthDate)
        insurancePlan = try c.decodeIfPresent(String.self, forKey: .insurancePlan) ?? ""
        insuranceDetail = try c.decodeIfPresent(String.self, forKey: .insuranceDetail) ?? ""
        memberID = try c.decodeIfPresent(String.self, forKey: .memberID) ?? ""
        conditions = try c.decodeIfPresent([Item].self, forKey: .conditions) ?? []
        allergies = try c.decodeIfPresent([Item].self, forKey: .allergies) ?? []
        pastMeds = try c.decodeIfPresent([Item].self, forKey: .pastMeds) ?? []
    }
}

/// Keeps the health profile, name included, in a file in MEDI's own storage with complete iOS Data
/// Protection, so it's encrypted whenever the iPhone is locked. (UserDefaults has no such protection.)
@MainActor
@Observable
final class HealthProfileStore {
    static let shared = HealthProfileStore()

    private(set) var profile: HealthProfile
    /// False while the saved file is there but can't be read, as when MEDI starts on a locked iPhone.
    /// Nothing is saved then, so the real profile is never replaced by an empty one.
    private var loaded = false

    /// Where older versions kept the profile, and the name.
    private static let legacyKey = "healthProfile"
    static let legacyNameKey = "patientName"
    private static let log = Logger(subsystem: "com.emmagelman.medi", category: "storage")

    private static var fileURL: URL {
        URL.applicationSupportDirectory.appending(path: "HealthProfile.json")
    }

    private init() {
        profile = HealthProfile()
        load()
    }

    /// Reads the profile again if it couldn't be read before (called when the iPhone is unlocked).
    func reloadIfNeeded() {
        if !loaded { load() }
    }

    private func load(defaults: UserDefaults = .standard) {
        if FileManager.default.fileExists(atPath: Self.fileURL.path) {
            guard let data = try? Data(contentsOf: Self.fileURL) else {
                Self.log.info("The health profile can't be read yet; the iPhone is probably locked")
                return
            }
            if let saved = try? JSONDecoder().decode(HealthProfile.self, from: data) {
                profile = saved
            } else {
                Self.log.error("The saved health profile is damaged; starting a new one")
            }
        } else if let data = defaults.data(forKey: Self.legacyKey),
                  let old = try? JSONDecoder().decode(HealthProfile.self, from: data) {
            profile = old
        }
        loaded = true
        // Move anything an older version kept in UserDefaults into the protected file.
        let hadLegacyProfile = defaults.object(forKey: Self.legacyKey) != nil
        if Self.adoptLegacyName(into: &profile, defaults: defaults) || hadLegacyProfile {
            if write(profile) {
                defaults.removeObject(forKey: Self.legacyKey)
                defaults.removeObject(forKey: Self.legacyNameKey)
            }
        }
    }

    /// Takes the name older versions kept in UserDefaults, unless the profile already has one. Returns
    /// whether there was one to move, so it can be deleted from UserDefaults once the profile is saved.
    static func adoptLegacyName(into profile: inout HealthProfile, defaults: UserDefaults) -> Bool {
        guard let old = defaults.string(forKey: legacyNameKey) else { return false }
        if profile.name.trimmingCharacters(in: .whitespaces).isEmpty {
            profile.name = old.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return true
    }

    func save(_ newProfile: HealthProfile) {
        reloadIfNeeded()
        guard loaded else {
            AppRouter.shared.saveError = "MEDI couldn't save your health details. Try again."
            return
        }
        profile = newProfile
        if !write(newProfile) {
            AppRouter.shared.saveError = "MEDI couldn't save your health details. Try again."
        }
    }

    /// Sets the person's name, keeping the rest of the profile.
    func setName(_ name: String) {
        var updated = profile
        updated.name = name
        save(updated)
    }

    /// Removes the profile (Settings, "Erase everything").
    func erase() {
        profile = HealthProfile()
        loaded = true
        try? FileManager.default.removeItem(at: Self.fileURL)
        UserDefaults.standard.removeObject(forKey: Self.legacyKey)
        UserDefaults.standard.removeObject(forKey: Self.legacyNameKey)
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
