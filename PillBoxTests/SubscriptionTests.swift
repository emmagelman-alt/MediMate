import StoreKit
import StoreKitTest
import SwiftData
import XCTest
@testable import PillBox

@MainActor
final class SubscriptionTests: XCTestCase {
    override func tearDown() async throws {
        Subscription.shared.set(false)
        try await super.tearDown()
    }

    func testFirstThreeMedicinesAreAlwaysFree() {
        XCTAssertEqual(Subscription.freeMedicationLimit, 3)
        for count in 0..<3 {
            XCTAssertTrue(Subscription.canAddMedication(medicationCount: count, unlimited: false))
        }
        XCTAssertFalse(Subscription.canAddMedication(medicationCount: 3, unlimited: false))
        XCTAssertFalse(Subscription.canAddMedication(medicationCount: 7, unlimited: false), "After a subscription ends, more than 3 stay but no new ones")
        XCTAssertTrue(Subscription.canAddMedication(medicationCount: 3, unlimited: true))
        XCTAssertTrue(Subscription.canAddMedication(medicationCount: 40, unlimited: true))
    }

    private func draft(_ name: String, _ strength: String) -> MedDraft {
        var parsed = ParsedLabel()
        parsed.name = name
        parsed.strength = strength
        return MedDraft(parsed: parsed)
    }

    func testOnlyANewFourthMedicineNeedsUnlimited() async throws {
        let container = try TestSupport.inMemoryContainer()
        let context = container.mainContext
        Subscription.shared.set(false)

        for (name, strength) in [("Lisinopril", "10 mg"), ("Metformin", "500 mg")] {
            XCTAssertNotNil(MedSaver.save(draft(name, strength), image: nil, context: context))
        }
        XCTAssertFalse(MedSaver.needsUnlimited(draft("Atorvastatin", "20 mg"), context: context), "The third is free")
        XCTAssertNotNil(MedSaver.save(draft("Atorvastatin", "20 mg"), image: nil, context: context))

        XCTAssertTrue(MedSaver.needsUnlimited(draft("Levothyroxine", "50 mcg"), context: context))
        XCTAssertFalse(MedSaver.needsUnlimited(draft("metformin", "500mg"), context: context), "A new bottle of a medicine already there is free")
        XCTAssertNotNil(MedSaver.save(draft("metformin", "500mg"), image: nil, context: context))
        XCTAssertNil(MedSaver.save(draft("Levothyroxine", "50 mcg"), image: nil, context: context), "Saving can't get past the limit either")
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Medication>()), 3)

        Subscription.shared.set(true)
        XCTAssertFalse(MedSaver.needsUnlimited(draft("Levothyroxine", "50 mcg"), context: context))
        XCTAssertNotNil(MedSaver.save(draft("Levothyroxine", "50 mcg"), image: nil, context: context))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<Medication>()), 4)
        AppRouter.shared.saveError = nil

        // Each save sets the alarms again in the background. Let those runs line up, then wait for them, so
        // none reads this test's in-memory medicines after they're gone.
        await Task.yield()
        await ReminderService.shared.rescheduleAll(context: context)
        withExtendedLifetime(container) {}
    }

    /// The StoreKit test file the scheme uses, so buying can be tried with no App Store account.
    private func storeKitSession() throws -> SKTestSession {
        let file = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Config/MEDI.storekit")
        let session = try SKTestSession(contentsOf: file)
        session.disableDialogs = true
        session.clearTransactions()
        return session
    }

    /// The subscription from the test file. Since iOS 26.5 the simulator only accepts a StoreKit test file
    /// when the tests are started from Xcode (Product > Test), not from `xcodebuild` in Terminal, so these
    /// tests skip there rather than fail. Reading the file itself is still checked by `SKTestSession`.
    private func testProduct() async throws -> Product {
        let products = try await Product.products(for: [Subscription.productID])
        guard let product = products.first else {
            throw XCTSkip("StoreKit test products didn't load. Run SubscriptionTests from Xcode (Product > Test); xcodebuild from Terminal can't load StoreKit test files on the simulator.")
        }
        return product
    }

    func testStoreKitFileOffersMEDIUnlimitedMonthly() async throws {
        let session = try storeKitSession()
        defer { session.clearTransactions() }
        let product = try await testProduct()

        XCTAssertEqual(product.price, Decimal(string: "2.99"))
        XCTAssertEqual(product.displayName, "MEDI Unlimited")
        XCTAssertEqual(product.subscription?.subscriptionPeriod.unit, .month)
        XCTAssertEqual(product.subscription?.subscriptionPeriod.value, 1)
        XCTAssertNil(product.subscription?.introductoryOffer, "No free trial for now")
    }

    func testBuyingTurnsUnlimitedOnAndExpiringOrRefundingTurnsItOff() async throws {
        let session = try storeKitSession()
        defer { session.clearTransactions() }
        let product = try await testProduct()

        await Subscription.shared.refresh()
        XCTAssertFalse(Subscription.shared.isUnlimited)

        guard case .success(.verified(let first)) = try await product.purchase() else { return XCTFail("Purchase didn't go through") }
        await first.finish()
        await Subscription.shared.refresh()
        XCTAssertTrue(Subscription.shared.isUnlimited)

        try session.expireSubscription(productIdentifier: Subscription.productID)
        await Subscription.shared.refresh()
        XCTAssertFalse(Subscription.shared.isUnlimited, "An ended subscription turns it off")

        guard case .success(.verified(let second)) = try await product.purchase() else { return XCTFail("Second purchase didn't go through") }
        await second.finish()
        await Subscription.shared.refresh()
        XCTAssertTrue(Subscription.shared.isUnlimited)

        try session.refundTransaction(identifier: UInt(second.id))
        await Subscription.shared.refresh()
        XCTAssertFalse(Subscription.shared.isUnlimited, "A refund turns it off")
    }
}
