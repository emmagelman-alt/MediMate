import StoreKit
import SwiftUI

/// The MEDI Unlimited offer. Shown when someone adds a new medicine while they already have 3, and from
/// Settings. Apple's subscription view shows the price, the renewal period and that it renews
/// automatically; the buttons below add Restore Purchases and the Terms of Use and Privacy Policy links.
struct UnlimitedPaywall: View {
    /// Runs once MEDI Unlimited is on, such as finishing the medicine that was being added.
    var onUnlocked: () -> Void = {}
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SubscriptionStoreView(productIDs: [Subscription.productID]) {
            VStack(spacing: 14) {
                Image(systemName: "pills.fill")
                    .font(.system(size: 40))
                    .foregroundStyle(Medi.sunArm)
                    .frame(width: 84, height: 84)
                    .background(Medi.accent.opacity(0.25), in: Circle())
                Text("Add more medicines")
                    .font(.karla(30, .bold))
                    .foregroundStyle(Medi.ink)
                Text("Your first \(Subscription.freeMedicationLimit) medicines are free, always. MEDI Unlimited lets you add as many as you take.")
                    .font(.karla(18))
                    .foregroundStyle(Medi.ink)
                Text("Medicines already in your pill box keep their alarms, with or without it. A new bottle of one of them is always free.")
                    .font(.karla(15))
                    .foregroundStyle(Medi.inkSecondary.opacity(0.75))
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.top, 12)
        }
        .storeButton(.visible, for: .restorePurchases)
        .storeButton(.visible, for: .policies)
        .storeButton(.visible, for: .cancellation)
        .subscriptionStorePolicyDestination(url: Subscription.termsOfUseURL, for: .termsOfService)
        .subscriptionStorePolicyDestination(url: Subscription.privacyPolicyURL, for: .privacyPolicy)
        .onInAppPurchaseCompletion { _, result in
            guard case .success(.success(.verified(let transaction))) = result else { return }
            await transaction.finish()
            await Subscription.shared.refresh()
        }
        // A purchase here, Restore Purchases, or a purchase finished on another device. Runs once, so the
        // medicine being added is never saved twice.
        .onChange(of: Subscription.shared.isUnlimited) { _, unlimited in
            guard unlimited, !finished else { return }
            finished = true
            dismiss()
            onUnlocked()
        }
    }

    @State private var finished = false
}
