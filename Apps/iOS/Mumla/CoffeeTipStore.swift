import Combine
import Foundation

enum CoffeeTip: String, CaseIterable, Identifiable, Sendable {
    case coffee, fika, round
    var id: String { "com.mumla.app.tip.\(rawValue)" }
    init?(productID: String) {
        guard let tip = Self.allCases.first(where: { $0.id == productID }) else { return nil }
        self = tip
    }
}

struct CoffeeTipOffer: Identifiable, Equatable, Sendable {
    let tip: CoffeeTip
    let displayPrice: String
    var id: String { tip.id }
}

enum CoffeeTipPurchase: Equatable {
    case purchased, cancelled, pending
}

enum CoffeeTipError: Error { case unavailable, unverified }

@MainActor
protocol CoffeeTipClient {
    var paymentsAllowed: Bool { get }
    func offers() async throws -> [CoffeeTipOffer]
    func purchase(_ tip: CoffeeTip) async throws -> CoffeeTipPurchase
    func observe(_ received: @escaping @MainActor (CoffeeTip) -> Void) async
}

@MainActor
final class CoffeeTipStore: ObservableObject {
    enum Notice: Equatable {
        case thanks(CoffeeTip), pending, failed, unverified
    }

    @Published private(set) var offers: [CoffeeTipOffer] = []
    @Published private(set) var isLoading = false
    @Published private(set) var loadFailed = false
    @Published private(set) var purchasing: CoffeeTip?
    @Published private(set) var notice: Notice?
    @Published private(set) var awaitingApproval = false
    private let client: any CoffeeTipClient
    private var observing = false

    var paymentsAllowed: Bool { client.paymentsAllowed }
    var canPurchase: Bool { paymentsAllowed && !isLoading && purchasing == nil && !awaitingApproval }

    init(client: any CoffeeTipClient = StoreKitCoffeeTipClient()) { self.client = client }

    func load() async {
        guard !isLoading, purchasing == nil else { return }
        isLoading = true
        loadFailed = false
        defer { isLoading = false }
        do {
            let loaded = try await client.offers()
            offers = CoffeeTip.allCases.compactMap { tip in
                loaded.first { $0.tip == tip && !$0.displayPrice.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            }
        } catch is CancellationError {
            return
        } catch {
            offers = []
            loadFailed = true
        }
    }

    func purchase(_ tip: CoffeeTip) async {
        guard canPurchase, offers.contains(where: { $0.tip == tip }) else { return }
        purchasing = tip
        notice = nil
        defer { purchasing = nil }
        do {
            switch try await client.purchase(tip) {
            case .purchased:
                awaitingApproval = false
                notice = .thanks(tip)
            case .cancelled:
                break
            case .pending:
                // Approval may arrive while the purchase call is still returning.
                if notice != .thanks(tip) {
                    awaitingApproval = true
                    notice = .pending
                }
            }
        } catch is CancellationError {
            return
        } catch CoffeeTipError.unverified {
            if notice != .thanks(tip) {
                awaitingApproval = true
                notice = .unverified
            }
        } catch {
            if notice != .thanks(tip) { notice = .failed }
        }
    }

    func observeTransactions() async {
        guard !observing else { return }
        observing = true
        defer { observing = false }
        await client.observe { [weak self] tip in
            self?.awaitingApproval = false
            self?.notice = .thanks(tip)
        }
    }

    static func forApplication() -> CoffeeTipStore {
        #if DEBUG
        if CommandLine.arguments.contains("--ui-testing"), CommandLine.arguments.contains("--coffee-tips-fixture") {
            return CoffeeTipStore(client: CoffeeTipFixtureClient())
        }
        #endif
        return CoffeeTipStore()
    }
}
