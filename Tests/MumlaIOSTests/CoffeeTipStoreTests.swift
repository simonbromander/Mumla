import Foundation
import XCTest
@testable import Mumla

@MainActor
final class CoffeeTipStoreTests: XCTestCase {
    func testProductIdentifiersAreUniqueAndUnrelatedProductsAreRejected() {
        XCTAssertEqual(Set(CoffeeTip.allCases.map(\.id)).count, 3)
        for tip in CoffeeTip.allCases { XCTAssertEqual(CoffeeTip(productID: tip.id), tip) }
        XCTAssertNil(CoffeeTip(productID: "unrelated.product"))
    }

    func testLoadingDoesNotPurchaseAndKeepsStorePricesInTierOrder() async {
        let client = TipClientSpy()
        client.loaded = [.init(tip: .round, displayPrice: "€9.99"), .init(tip: .coffee, displayPrice: "€1.99"),
                         .init(tip: .coffee, displayPrice: "duplicate"), .init(tip: .fika, displayPrice: " ")]
        let store = CoffeeTipStore(client: client)
        await store.load()
        XCTAssertEqual(store.offers, [.init(tip: .coffee, displayPrice: "€1.99"), .init(tip: .round, displayPrice: "€9.99")])
        XCTAssertEqual(client.purchases, [])
        XCTAssertFalse(store.isLoading)
        XCTAssertNil(store.notice)
    }

    func testMissingAndOfflineProductsNeverAllowPurchaseAndCanReload() async {
        let client = TipClientSpy()
        client.loaded = []
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.coffee)
        XCTAssertTrue(client.purchases.isEmpty)
        client.loadError = URLError(.notConnectedToInternet)
        await store.load()
        XCTAssertTrue(store.loadFailed)
        XCTAssertTrue(store.offers.isEmpty)
        client.loadError = nil
        client.loaded = TipClientSpy.exampleOffers
        await store.load()
        XCTAssertFalse(store.loadFailed)
        XCTAssertEqual(store.offers.count, 3)
        XCTAssertTrue(client.purchases.isEmpty)
    }

    func testRestrictedPaymentsDoNotCallPurchase() async {
        let client = TipClientSpy()
        client.paymentsAllowed = false
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.coffee)
        XCTAssertFalse(store.canPurchase)
        XCTAssertTrue(client.purchases.isEmpty)
    }

    func testOneTapCreatesExactlyOnePurchaseAndCancellationIsNeutral() async {
        let client = TipClientSpy()
        client.outcome = .cancelled
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.coffee)
        XCTAssertEqual(client.purchases, [.coffee])
        XCTAssertNil(store.notice)
        XCTAssertTrue(store.canPurchase)
    }

    func testSuccessThanksTheUserAndAllowsAnotherVoluntaryTip() async {
        let client = TipClientSpy()
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.fika)
        XCTAssertEqual(store.notice, .thanks(.fika))
        XCTAssertNil(store.purchasing)
        XCTAssertTrue(store.canPurchase)
        await store.purchase(.fika)
        XCTAssertEqual(client.purchases, [.fika, .fika])
    }

    func testPendingApprovalBlocksRepeatPurchaseForCurrentPresentation() async {
        let client = TipClientSpy()
        client.outcome = .pending
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.round)
        await store.purchase(.round)
        XCTAssertEqual(client.purchases, [.round])
        XCTAssertEqual(store.notice, .pending)
        XCTAssertFalse(store.canPurchase)
        client.observedTip = .round
        await store.observeTransactions()
        XCTAssertEqual(store.notice, .pending)
        XCTAssertTrue(store.awaitingApproval)
        XCTAssertFalse(store.canPurchase)
    }

    func testNoCallbackRecoveryRequiresReopeningSupportAndWarnsBeforeAnotherTip() async {
        let client = TipClientSpy()
        client.outcome = .pending
        let store = CoffeeTipStore(client: client)
        let presentation = UUID()
        store.beginPresentation(presentation)
        await store.load()
        await store.purchase(.coffee)
        XCTAssertFalse(store.showsEarlierRequestWarning)

        // A declined request sends no callback. A reload or a task restarting
        // in the same sheet must not silently recover or begin another charge.
        await store.load()
        store.beginPresentation(presentation)
        XCTAssertEqual(store.notice, .pending)
        XCTAssertFalse(store.canPurchase)
        await store.purchase(.fika)
        XCTAssertEqual(client.purchases, [.coffee])

        // The view supplies a fresh ID only when Support Mumla is reopened.
        store.beginPresentation(UUID())
        await store.load()
        XCTAssertNil(store.notice)
        XCTAssertFalse(store.awaitingApproval)
        XCTAssertTrue(store.canPurchase)
        XCTAssertTrue(store.showsEarlierRequestWarning)
        XCTAssertEqual(client.purchases, [.coffee])

        // A background confirmation does not prove which request completed,
        // so the warning survives it and a new, explicitly chosen tip.
        client.observedTip = .coffee
        await store.observeTransactions()
        XCTAssertTrue(store.showsEarlierRequestWarning)
        XCTAssertEqual(client.purchases, [.coffee])
        client.outcome = .purchased
        await store.purchase(.fika)
        XCTAssertEqual(client.purchases, [.coffee, .fika])
        XCTAssertEqual(store.notice, .thanks(.fika))
        XCTAssertTrue(store.showsEarlierRequestWarning)
    }

    func testDifferentTierUpdateDoesNotResolvePendingRequest() async {
        let client = TipClientSpy()
        client.outcome = .pending
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.coffee)

        client.observedTip = .fika
        await store.observeTransactions()
        XCTAssertEqual(store.notice, .pending)
        XCTAssertTrue(store.awaitingApproval)
        XCTAssertFalse(store.canPurchase)
        await store.purchase(.round)
        XCTAssertEqual(client.purchases, [.coffee])
    }

    func testUnverifiedPurchaseNeverThanksOrAllowsAnotherCharge() async {
        let client = TipClientSpy()
        client.purchaseError = CoffeeTipError.unverified
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.coffee)
        XCTAssertEqual(store.notice, .unverified)
        XCTAssertFalse(store.canPurchase)
        client.observedTip = .coffee
        await store.observeTransactions()
        store.beginPresentation(UUID())
        await store.load()
        XCTAssertEqual(store.notice, .unverified)
        XCTAssertFalse(store.canPurchase)
        await store.purchase(.coffee)
        XCTAssertEqual(client.purchases, [.coffee])
    }

    func testFailureDoesNotRetryAndOnlyAnExplicitNewTapRetries() async {
        let client = TipClientSpy()
        client.purchaseError = URLError(.timedOut)
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.coffee)
        XCTAssertEqual(store.notice, .failed)
        XCTAssertEqual(client.purchases, [.coffee])
        XCTAssertTrue(store.canPurchase)
        client.purchaseError = nil
        await store.purchase(.coffee)
        XCTAssertEqual(client.purchases, [.coffee, .coffee])
        XCTAssertEqual(store.notice, .thanks(.coffee))
    }

    func testConcurrentTapAndReloadCannotStartAnotherPurchase() async {
        let client = TipClientSpy()
        var entered: CheckedContinuation<Void, Never>?
        var release: CheckedContinuation<CoffeeTipPurchase, Never>?
        client.purchaseHandler = {
            await withCheckedContinuation { continuation in release = continuation; entered?.resume() }
        }
        let store = CoffeeTipStore(client: client)
        await store.load()
        let first = Task { await store.purchase(.coffee) }
        await withCheckedContinuation { entered = $0 }
        XCTAssertEqual(store.purchasing, .coffee)
        store.beginPresentation(UUID())
        XCTAssertFalse(store.canPurchase)
        await store.purchase(.fika)
        await store.load()
        XCTAssertEqual(client.purchases, [.coffee])
        XCTAssertEqual(client.loadCount, 1)
        release?.resume(returning: .purchased)
        await first.value
        XCTAssertNil(store.purchasing)
    }

    func testOlderSameTierUpdateDuringNewRequestDoesNotResolveIt() async {
        let client = TipClientSpy()
        client.outcome = .pending
        let store = CoffeeTipStore(client: client)
        store.beginPresentation(UUID())
        await store.load()
        await store.purchase(.coffee)
        store.beginPresentation(UUID())
        XCTAssertTrue(store.showsEarlierRequestWarning)

        // This could be the first request completing during the second one.
        // The tier alone cannot distinguish it from an early approval.
        client.observedTip = .coffee
        client.purchaseHandler = { await store.observeTransactions(); return .pending }
        await store.purchase(.coffee)
        XCTAssertEqual(store.notice, .pending)
        XCTAssertTrue(store.awaitingApproval)
        XCTAssertFalse(store.canPurchase)
        XCTAssertEqual(client.purchases, [.coffee, .coffee])
    }

    func testOlderSameTierUpdateCannotHideUnverifiedResult() async {
        let client = TipClientSpy()
        let store = CoffeeTipStore(client: client)
        await store.load()
        client.observedTip = .coffee
        client.purchaseHandler = {
            await store.observeTransactions()
            throw CoffeeTipError.unverified
        }
        await store.purchase(.coffee)
        XCTAssertEqual(store.notice, .unverified)
        XCTAssertFalse(store.canPurchase)
        store.beginPresentation(UUID())
        XCTAssertFalse(store.canPurchase)
        XCTAssertEqual(client.purchases, [.coffee])
    }

    func testUpdateDoesNotReplaceFailedAttemptOrRetryIt() async {
        let client = TipClientSpy()
        client.purchaseError = URLError(.timedOut)
        let store = CoffeeTipStore(client: client)
        await store.load()
        await store.purchase(.coffee)
        client.observedTip = .coffee
        await store.observeTransactions()
        XCTAssertEqual(store.notice, .failed)
        XCTAssertTrue(store.canPurchase)
        XCTAssertEqual(client.purchases, [.coffee])
    }

    func testIdleVerifiedUpdateStillThanksWithoutStartingPurchase() async {
        let client = TipClientSpy()
        client.observedTip = .round
        let store = CoffeeTipStore(client: client)
        await store.observeTransactions()
        XCTAssertEqual(store.notice, .thanks(.round))
        XCTAssertFalse(store.awaitingApproval)
        XCTAssertTrue(client.purchases.isEmpty)
    }
}

@MainActor
private final class TipClientSpy: CoffeeTipClient {
    static var exampleOffers: [CoffeeTipOffer] {
        CoffeeTip.allCases.map { CoffeeTipOffer(tip: $0, displayPrice: "19 kr") }
    }
    var paymentsAllowed = true
    var loaded = exampleOffers
    var loadError: Error?
    var purchaseError: Error?
    var outcome = CoffeeTipPurchase.purchased
    var purchases: [CoffeeTip] = []
    var loadCount = 0
    var observedTip: CoffeeTip?
    var purchaseHandler: (() async throws -> CoffeeTipPurchase)?
    func offers() async throws -> [CoffeeTipOffer] {
        loadCount += 1
        if let loadError { throw loadError }
        return loaded
    }
    func purchase(_ tip: CoffeeTip) async throws -> CoffeeTipPurchase {
        purchases.append(tip)
        if let purchaseError { throw purchaseError }
        if let purchaseHandler { return try await purchaseHandler() }
        return outcome
    }
    func observe(_ received: @escaping @MainActor (CoffeeTip) -> Void) async {
        if let observedTip { received(observedTip) }
    }
}
