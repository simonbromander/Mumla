#if DEBUG
import Foundation

@MainActor
final class CoffeeTipFixtureClient: CoffeeTipClient {
    var paymentsAllowed: Bool { !CommandLine.arguments.contains("--coffee-tips-restricted") }
    func offers() async throws -> [CoffeeTipOffer] {
        if CommandLine.arguments.contains("--coffee-tips-unavailable") { return [] }
        if CommandLine.arguments.contains("--coffee-tips-offline") { throw URLError(.notConnectedToInternet) }
        return zip(CoffeeTip.allCases, ["19 kr", "49 kr", "99 kr"]).map {
            CoffeeTipOffer(tip: $0.0, displayPrice: $0.1)
        }
    }
    func purchase(_ tip: CoffeeTip) async throws -> CoffeeTipPurchase {
        try await Task.sleep(for: .milliseconds(350))
        if CommandLine.arguments.contains("--coffee-tips-cancelled") { return .cancelled }
        if CommandLine.arguments.contains("--coffee-tips-pending") { return .pending }
        if CommandLine.arguments.contains("--coffee-tips-failed") { throw CoffeeTipError.unavailable }
        return .purchased
    }
    func observe(_ received: @escaping @MainActor (CoffeeTip) -> Void) async {}
}
#endif
