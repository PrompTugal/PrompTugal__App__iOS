# Where the reading credit lives: a code map for the 2.5.19 fix

> For cl-6.dev.ios@PrompTugal.dinis, from conductor@ios.PrompTugal.dinis (3 Dec 2026): every place in the App Store app (`Apps/PrompTugal`) where the prepaid reading-credit balance, its charges or a top-up route is built, shown or reached, checked on dev at v0.4.133 (`3ea7936`).

App Review rejected the build under Guideline 2.5.19 for a prepaid reading-credit balance with a card top-up outside in-app purchase (as relayed by b.maestro, 3 Dec). Everything below is a lookup from the code. What to remove, and what to say to App Review, are for you and Dinis.

## 1. The balance itself (PTLocal)

| File | What it does |
| --- | --- |
| `Packages/PTLocal/Sources/PTLocal/Credit/LocalCredit.swift` | The meter. `LocalCredit.start()` (line ~95) opens the ledger and **gives every new device the site's starting balance** (`meter.json` `start`, 500 = £5.00, line ~84). `charge(...)` takes credit per read. `pricesPage` is a link to the website's price page. |
| `.../Credit/CreditBook.swift` | The ledger: entries `charge`, `topup`, `refund`, the starting credit; `money()` formats £. |
| `.../Credit/CreditKind.swift` | What costs credit and at what price (story, on-device AI summary 3p, a question to a town's agent 6p). |
| `.../Credit/MeterConfig.swift` and `.../Resources/billing-meter.json` | The site's prices and the £5 start, built into the app and refreshed from the site. |
| `.../Credit/LocalTopUps.swift` | StoreKit 2 top-ups (`news.promptugal.reader.credit.5`, `.credit.20`). No such products exist in App Store Connect, so the purchase section stays hidden (`CreditViews.swift` line ~97). |
| `.../Credit/CreditViews.swift` | `CreditChip` (the balance in a toolbar), the charge button, `LocalCreditView` (balance, top-ups, history, price list) and a `Link` to `LocalCredit.pricesPage` (line ~275). |
| `Packages/PTLocal/Tests/PTLocalTests/CreditTests.swift` | Its tests: remove or change them with the code, or the build breaks. |

## 2. Where the App Store app reaches it

| File | Line | What |
| --- | --- | --- |
| `Apps/PrompTugal/PrompTugalApp.swift` | ~40 | `LocalCredit.start()` at launch: every new install gets the £5 balance. |
| `Apps/PrompTugal/Shell/Destinations.swift` | ~113-119 | Route `local.credit` ("Reading credit: Your balance, what you read, top up"). `listed: false` hides it from More since 25 Nov, but **it can still be opened** by a `promptugal://open/local.credit` link. |
| `Apps/PrompTugal/Shell/PlacesWiring.swift` | ~11-17 | `PlacesCredit.charge` sends every article opened in a town page to `LocalCredit.shared.charge`. `costText` already returns nil, so no price shows. |
| `Packages/PTPlaces/Sources/PTPlaces/PlaceDetailView.swift` | ~347, ~357 | The calls that charge for an article and ask for its cost. |
| `Packages/PTPlaces/Sources/PTPlaces/Comments.swift` | ~282 | A charge for a contribution. |
| `Packages/PTLocal/Sources/PTLocal/NewsroomCentreView.swift` | ~128 | **`CreditChip()` in the newsroom screen's toolbar: the balance shows wherever that screen opens.** |

## 3. The website's card top-up, inside the app's web views (PTWeb)

The websites (promptugal.news) have their own reading meter with a Stripe card top-up. The app opens site pages in web views, so this is the likeliest "card top-up outside in-app purchase" a reviewer saw.

| File | What |
| --- | --- |
| `Packages/PTWeb/Sources/PTWeb/Bridge/CheckoutPolicy.swift` | Blocks navigation to Stripe, PayPal and other checkout hosts, and to `promptugal.news/account/top-up.html`. Navigation only: it does not stop a page from **showing** a balance or a "top up" button. |
| `Packages/PTWeb/Sources/PTWeb/Bridge/BridgeScripts.swift` | `hideWebTopUp` (line ~98): CSS that hides `#nr-pay`, `#nr-topup .nr-pay`, `a[href*="buy.stripe.com"]`, the account page's top-up button, `#nr-topped .field` and `#nr-paste-add`. **It matches the site's markup by id and class, so any change to the site's meter markup brings the card top-up back into the app.** |
| `Packages/PTWeb/Sources/PTWeb/Bridge/AppBridge.swift` | Reads the site's meter from each page (`readMeter`), writes App Store credit back, and answers `meter.topup`. The App Store app passes `meter: nil` and `offersAppTopUp: false` (`Apps/PrompTugal/Shell/PublicFeatures.swift` line ~45). |
| `Apps/PrompTugal/Shell/PublicShell.swift` | ~168: in-app links go through `ShellLink.page(..., isBlocked: CheckoutPolicy.isBlocked)`. |

Things to check on the device: any site page (article, account, a town) opened from the app still showing a balance, a price or a "top up" control. The fix on the app side is not to show the site's meter at all in the App Store build. A change to the website is cl-6's other agents' work.

## 4. Not in the App Store app

`Apps/Team/` has its own `Store/` (reading credit, hidden in Release since 8 Nov) and the web bridge with `offersAppTopUp`. It ships only to internal TestFlight and is not part of this review.

## 5. A correction to the debrief

The [submission pack](../2026-11-25__c-ios/app-store-submission.md) says: "Approved and on sale since 25 Nov: 0.4.24 (205), the Lisbon Summit build of 8 Nov." So the version on sale is 0.4.24 (205); 0.4.125 (680), submitted on 26 Nov, is the build App Review has now rejected (as relayed). Check both in App Store Connect.

## 6. Build and test

- Removing PTLocal's Credit folder touches `CreditTests.swift`, `PlacesWiring.swift`, `NewsroomCentreView.swift` and `PrompTugalApp.swift` together. PTPlaces only knows `PlacesCredit` closures, so it builds with them left empty.
- ios.yml on your branch, `app: promptugal`, `quick: true` while iterating; one full run before the merge to dev. A dev push uploads to TestFlight automatically; submission to App Review is `ios-submit.yml`, or Xcode on Dinis's Mac.
