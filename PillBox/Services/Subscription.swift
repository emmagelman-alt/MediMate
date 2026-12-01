import Foundation
import os
import StoreKit

/// MEDI Unlimited. The first 3 medicines are free forever, with every feature. The monthly subscription
/// only allows adding more. Nothing that's already set up is ever locked: medicines added while subscribed
/// keep their alarms, and can still be edited, refilled or deleted, after the subscription ends.
@MainActor
@Observable
final class Subscription {
    static let shared = Subscription()

    /// The App Store Connect product, and the one in `Config/MEDI.storekit`.
    static let productID = "medi.unlimited.monthly"
    /// Medicines anyone can have without the subscription.
    static let freeMedicationLimit = 3

    /// Linked from the paywall, as Apple's guideline 3.1.2 requires.
    static let termsOfUseURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacyPolicyURL = URL(string: "https://emmagelman-alt.github.io/15-113-portoflio/medi/privacy.html")!
    /// The Support URL given to App Store Connect, also linked from Settings → About.
    static let supportURL = URL(string: "https://emmagelman-alt.github.io/15-113-portoflio/medi/support.html")!

    /// Whether MEDI Unlimited is active. Remembered between launches, so it holds before StoreKit answers
    /// and on an iPhone without signal.
    private(set) var isUnlimited: Bool

    private static let rememberedKey = "mediUnlimitedActive"
    private static let log = Logger(subsystem: "com.emmagelman.PillBox", category: "subscription")
    private var updates: Task<Void, Never>?

    private init() {
        isUnlimited = UserDefaults.standard.bool(forKey: Self.rememberedKey)
    }

    /// Whether someone who has `medicationCount` medicines may add another new one.
    nonisolated static func canAddMedication(medicationCount: Int, unlimited: Bool) -> Bool {
        unlimited || medicationCount < freeMedicationLimit
    }

    func canAddMedication(medicationCount: Int) -> Bool {
        Self.canAddMedication(medicationCount: medicationCount, unlimited: isUnlimited)
    }

    /// Called once at launch: follows purchases, renewals, cancellations and refunds made anywhere (another
    /// device, Settings, Family Sharing), and checks what's active now.
    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let transaction) = update { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task { await refresh() }
    }

    /// Reads the active subscription from StoreKit.
    func refresh() async {
        var active = false
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement,
                  transaction.productID == Self.productID,
                  transaction.revocationDate == nil else { continue }
            if let expires = transaction.expirationDate, expires < Date() { continue }
            active = true
        }
        set(active)
    }

    /// "Restore Purchases": asks the App Store for this Apple Account's purchases. Returns whether MEDI
    /// Unlimited is on afterwards.
    func restore() async -> Bool {
        do {
            try await AppStore.sync()
        } catch {
            Self.log.error("Restore failed: \(error.localizedDescription, privacy: .public)")
        }
        await refresh()
        return isUnlimited
    }

    func set(_ active: Bool) {
        guard active != isUnlimited || UserDefaults.standard.object(forKey: Self.rememberedKey) == nil else { return }
        isUnlimited = active
        UserDefaults.standard.set(active, forKey: Self.rememberedKey)
        Self.log.info("MEDI Unlimited \(active ? "on" : "off", privacy: .public)")
    }
}
