import MumlaUI
import SwiftUI

struct CoffeeTipView: View {
    @MumlaTheme private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @ObservedObject var store: CoffeeTipStore

    var body: some View {
        VStack(spacing: 0) {
            MumlaPanelHeader(mText("Stöd Mumla", "Support Mumla"), closeLabel: mText("Klart", "Done"),
                             closeIdentifier: "support.close") { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Label(mText("Bjud på en kaffe", "Buy me a coffee"), systemImage: "cup.and.saucer")
                        .mumlaFont(.title2, weight: .semibold).accessibilityAddTraits(.isHeader)
                    Text(mText("Mumla är gratis och öppen källkod. Tack för att du stöttar utvecklingen.",
                               "Mumla is free and open source. Thank you for supporting its development."))
                        .foregroundStyle(palette.secondary)
                    VStack(spacing: 12) {
                        if store.isLoading && store.offers.isEmpty {
                            ProgressView(mText("Hämtar priser…", "Loading prices…"))
                                .frame(maxWidth: .infinity, minHeight: 80)
                                .accessibilityIdentifier("support.loading")
                        } else if store.offers.isEmpty {
                            Text(store.loadFailed
                                 ? mText("Köpen kunde inte hämtas. Kontrollera anslutningen och försök igen.", "Purchases couldn't be loaded. Check your connection and try again.")
                                 : mText("Stödköp är inte tillgängliga just nu.", "Tips aren't available right now."))
                                .foregroundStyle(palette.secondary).accessibilityIdentifier("support.unavailable")
                            Button { Task { await store.load() } } label: {
                                Label(mText("Försök igen", "Try again"), systemImage: "arrow.clockwise")
                                    .frame(maxWidth: .infinity, minHeight: 44).padding(8)
                            }.buttonStyle(MumlaKeyStyle()).accessibilityIdentifier("support.retry")
                        } else {
                            ForEach(store.offers) { offer in tipButton(offer) }
                        }
                    }
                    if !store.paymentsAllowed {
                        Text(mText("Köp inuti appar är avstängda på den här enheten.", "In-app purchases are disabled on this device."))
                            .foregroundStyle(palette.secondary).accessibilityIdentifier("support.restricted")
                    }
                    if let notice = store.notice {
                        Label(noticeText(notice), systemImage: noticeSymbol(notice))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("support.notice")
                    }
                    Divider()
                    Text(mText("Frivilligt engångsstöd via Apple. Ingen prenumeration och inga funktioner låses upp.",
                               "An optional, one-time tip through Apple. No subscription and no features to unlock."))
                        .mumlaFont(.callout).foregroundStyle(palette.secondary)
                }.padding(24).frame(maxWidth: 560, alignment: .leading).frame(maxWidth: .infinity)
            }
        }
        .background { MumlaBackdrop() }
        .foregroundStyle(palette.ink).tint(palette.accent).mumlaFont(.body)
        .mumlaAppearance().presentationBackground(palette.background)
        .task { await store.load() }
        .onChange(of: store.notice) { _, notice in
            if case .some(.thanks) = notice { MumlaFeedback.success() }
        }
    }

    private func tipButton(_ offer: CoffeeTipOffer) -> some View {
        Button { Task { await store.purchase(offer.tip) } } label: {
            HStack(spacing: 16) {
                Image(systemName: "cup.and.saucer").foregroundStyle(palette.accent).accessibilityHidden(true)
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(title(offer.tip)); Text(offer.displayPrice).foregroundStyle(palette.secondary)
                    }
                    Spacer(minLength: 0)
                } else {
                    Text(title(offer.tip)).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    Text(offer.displayPrice).fixedSize()
                }
                if store.purchasing == offer.tip {
                    ProgressView().accessibilityLabel(mText("Väntar på Apple", "Waiting for Apple"))
                }
            }.frame(maxWidth: .infinity, minHeight: 36, alignment: .leading).padding(16)
        }
        .buttonStyle(MumlaKeyStyle()).disabled(!store.canPurchase)
        .accessibilityLabel("\(title(offer.tip)), \(offer.displayPrice)")
        .accessibilityHint(mText("Engångsköp via Apple", "One-time purchase through Apple"))
        .accessibilityIdentifier("support.tip.\(offer.tip.rawValue)")
    }

    private func title(_ tip: CoffeeTip) -> String {
        switch tip {
        case .coffee: mText("En kaffe", "A coffee")
        case .fika: mText("En fika", "A fika")
        case .round: mText("Jag bjuder laget runt", "A round of coffees")
        }
    }
    private func noticeText(_ notice: CoffeeTipStore.Notice) -> String {
        switch notice {
        case .thanks: mText("Tack för kaffet och för ditt stöd!", "Thank you for the coffee and your support!")
        case .pending: mText("Köpet väntar på godkännande. Du kan fortsätta använda Mumla.", "Your purchase is awaiting approval. You can keep using Mumla.")
        case .failed: mText("Köpet kunde inte slutföras. Försök igen när det passar.", "The purchase couldn't be completed. Try again when you're ready.")
        case .unverified: mText("Köpet kunde inte verifieras. Kontrollera köpet hos Apple innan du försöker igen.", "The purchase couldn't be verified. Check your purchase with Apple before trying again.")
        }
    }
    private func noticeSymbol(_ notice: CoffeeTipStore.Notice) -> String {
        switch notice {
        case .thanks: "checkmark.circle"
        case .pending: "clock"
        case .failed, .unverified: "exclamationmark.triangle"
        }
    }
}
