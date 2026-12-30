import StoreKit

@MainActor
final class StoreKitCoffeeTipClient: CoffeeTipClient {
    private var products: [String: Product] = [:]
    var paymentsAllowed: Bool { AppStore.canMakePayments }

    func offers() async throws -> [CoffeeTipOffer] {
        let fetched = try await Product.products(for: CoffeeTip.allCases.map(\.id))
        products = Dictionary(uniqueKeysWithValues: fetched.filter {
            $0.type == .consumable && CoffeeTip(productID: $0.id) != nil
        }.map { ($0.id, $0) })
        return CoffeeTip.allCases.compactMap { tip in
            products[tip.id].map { CoffeeTipOffer(tip: tip, displayPrice: $0.displayPrice) }
        }
    }

    func purchase(_ tip: CoffeeTip) async throws -> CoffeeTipPurchase {
        guard paymentsAllowed, let product = products[tip.id] else { throw CoffeeTipError.unavailable }
        switch try await product.purchase() {
        case .success(let result):
            guard await finish(result, expected: tip) == tip else { throw CoffeeTipError.unverified }
            return .purchased
        case .userCancelled: return .cancelled
        case .pending: return .pending
        @unknown default: throw CoffeeTipError.unavailable
        }
    }

    func observe(_ received: @escaping @MainActor (CoffeeTip) -> Void) async {
        let updates = Transaction.updates
        for await result in Transaction.unfinished {
            guard !Task.isCancelled else { return }
            if let tip = await finish(result) { received(tip) }
        }
        for await result in updates {
            guard !Task.isCancelled else { return }
            if let tip = await finish(result) { received(tip) }
        }
    }

    private func finish(_ result: VerificationResult<Transaction>, expected: CoffeeTip? = nil) async -> CoffeeTip? {
        guard case .verified(let transaction) = result,
              transaction.productType == .consumable,
              let tip = CoffeeTip(productID: transaction.productID),
              expected == nil || expected == tip else { return nil }
        await transaction.finish()
        return transaction.revocationDate == nil ? tip : nil
    }
}
