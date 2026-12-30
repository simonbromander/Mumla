# Optional iOS Tips

The App Store candidate keeps `MumlaTipsEnabled` false in the app Info.plist.
The support entry is hidden for all normal users until products and purchase
acceptance are configured. DEBUG fixtures can still exercise the sheet. Enable
the entry in a later build together with the configured products and review
information; this does not change prices or agreements automatically.

## Scope

Add Settings > Support Mumla to the containing iOS app. Use StoreKit 2 for
three repeatable, consumable tips: a coffee, a fika and a round. A tip never
unlocks features, starts a subscription or changes recording/transcription.
Keep the Classic/Rams style, System/Light/Dark and Swedish/English. Do not put
commerce in the keyboard, widget or Watch extension. Mac and the website are
outside this change; no external payment service/account is assumed.

## Privacy

The tip client reads product metadata and verified purchase transactions through
StoreKit, not recordings, transcript history, keyboard context or the clipboard.
Only Apple handles checkout. No receipt or transaction information is uploaded
to a developer server or written into settings/logs. The existing privacy
manifest's no-developer-data-collection declaration is unchanged for this feature;
Apple's payment processing is separate from collecting user data in Mumla.
Review App Store privacy answers again if reporting, analytics or a backend is
added later.

No app release, purchase, paid agreement, banking change or App Store Connect
product creation is authorized by implementation. Prices are an owner decision;
the app must display only Apple's localized product prices, never hardcoded
amounts. Missing/offline products get a retry state, not a fake purchase button.

## Implementation And Acceptance

- Fetch only the three known consumable products when the support sheet opens.
- Purchase only after a deliberate button tap. Disable concurrent purchases;
  handle cancellation, restricted payments, pending approval, unverified
  transactions and failures without blocking the rest of Mumla.
- Verify and finish successful tips locally. Observe transactions for delayed
  approvals and unfinished tips after relaunch. Never finish an unverified or
  unrelated transaction, and never retry a purchase automatically. A transaction
  update must not resolve a current request just because it has the same tier.
- Pending approval blocks new tips only for the current support-sheet
  presentation. Declined Ask to Buy requests provide no callback. Closing and
  reopening restores the options with a warning that an earlier request may
  still complete; it does not assert approval/denial or start a purchase.
  Unverified transactions remain blocked across reopening.
- No backend, receipt upload, analytics, purchase history sync, account or
  transcript access. Apple handles payment information. The developer's code
  neither receives nor stores card details. Consumable tips unlock nothing to
  restore; do not offer a misleading Restore button.
- Test orchestration with an injected client, StoreKit transactions with local
  testing where available, and the actual sheet in compact/large layouts,
  Classic, light/dark, Swedish/English and accessibility text sizes.
- DEBUG-only fixtures must not occur in a Release binary. No live purchase is
  needed for testing. Record any unavailable hardware/sandbox checks honestly.

## App Store Connect Setup

Under the existing Mumla app's In-App Purchases, create these **Consumable**
products, with the exact IDs below. Suggested names do not prescribe prices.

| Product ID | Swedish | English |
| --- | --- | --- |
| `com.mumla.app.tip.coffee` | En kaffe | A coffee |
| `com.mumla.app.tip.fika` | En fika | A fika |
| `com.mumla.app.tip.round` | Jag bjuder laget runt | A round of coffees |

Choose prices/availability and add Swedish/English descriptions stating that
the purchase is voluntary, one-time developer support with no digital benefit.
Provide a screenshot of the support sheet for review. The Account Holder must
complete Apple's Paid Apps Agreement, banking and tax requirements themselves.
Submit the first tips with the next iOS app version and explain the flow in
review notes. Keep the main app free. Before submission, test real sandbox
product discovery, purchase, cancellation and pending approval on an iPhone.

Apple explicitly permits developer tips through In-App Purchase in
[guideline 3.1.1](https://developer.apple.com/app-store/review/guidelines/#in-app-purchase).
See [purchase setup](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/overview-for-configuring-in-app-purchases/)
and [first-purchase review](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase/).
These are developer tips, not a claim of charitable or tax-deductible donations.

## Local StoreKit Testing

`Tests/MumlaIOSTests/CoffeeTips.storekit` contains local-only sample prices and
products, including an unrelated product for boundary testing. It is a test
bundle resource, never an app resource or an App Store Connect price setting.
The integration test requires `MUMLA_TEST_STOREKIT=1` in its test environment.
Select this configuration in Xcode's scheme StoreKit options when running it.

The installed iOS 26.5 Simulator returned `SKInternalErrorDomain Code=3` while
saving the local configuration, then failed product discovery. This is not a
passing transaction test. Apple acknowledges the same command-line testing
failure in [this developer support thread](https://developer.apple.com/forums/thread/826971).
Do not bypass receipt verification, inject configuration into system containers
or let this test contact real payment services to work around it. Keep the
integration test opt-in, run injected-client tests by default, and complete the
real local/sandbox transaction acceptance before submitting the feature.

## Verification

The final hosted iOS suite runs 40 tests with one explicit StoreKit-integration
skip and no failures. Sixteen injected-client cases cover offline/missing
offers, localized prices, restricted/cancelled/failed/unverified purchases,
concurrent taps, presentation-scoped pending recovery and unrelated/older
transaction updates. Actual Simulator UI fixtures cover purchase/result states,
Classic light/dark, Swedish/English, large text and closing/reopening a pending
request with a warning before a new voluntary choice. No real purchase was made.
The first local StoreKit integration attempt failed with the documented runtime
error above; mocks and UI fixtures are not a substitute for that acceptance.
App Store Connect products, pricing and agreements were not created or changed.
