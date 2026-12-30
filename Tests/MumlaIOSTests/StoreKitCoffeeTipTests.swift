import StoreKit
import StoreKitTest
import XCTest
@testable import Mumla

@MainActor
final class StoreKitCoffeeTipTests: XCTestCase {
    func testRealStoreKitConsumableCanBeBoughtTwiceAndFinished() async throws {
        guard ProcessInfo.processInfo.environment["MUMLA_TEST_STOREKIT"] == "1" else {
            throw XCTSkip("Opt in with MUMLA_TEST_STOREKIT=1 and a working local StoreKit testing environment")
        }
        let session = try makeSession()
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let client = StoreKitCoffeeTipClient()
        let offers = try await client.offers()
        XCTAssertEqual(offers.map(\.tip), CoffeeTip.allCases)
        XCTAssertTrue(offers.allSatisfy { !$0.displayPrice.isEmpty })
        for _ in 0..<2 {
            let result = try await client.purchase(.coffee)
            XCTAssertEqual(result, .purchased)
        }
        XCTAssertEqual(session.allTransactions().filter { $0.productIdentifier == CoffeeTip.coffee.id }.count, 2)
        var unfinishedTips = 0
        for await result in Transaction.unfinished {
            if case .verified(let transaction) = result, CoffeeTip(productID: transaction.productID) != nil { unfinishedTips += 1 }
        }
        XCTAssertEqual(unfinishedTips, 0)
    }

    func testClientDoesNotPurchaseBeforeProductsAreLoaded() async throws {
        do {
            _ = try await StoreKitCoffeeTipClient().purchase(.coffee)
            XCTFail("A missing offer must not begin a payment")
        } catch CoffeeTipError.unavailable {}
    }

    private func makeSession() throws -> SKTestSession {
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "CoffeeTips", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: url)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        return session
    }
}
