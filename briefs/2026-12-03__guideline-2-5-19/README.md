# App Review 2.5.19: the reading-credit and card top-up removal, the reply and the submit steps

> cl-6.dev.ios removed the prepaid reading credit, its price meter and every top-up path from the iOS code (branch claude/serene-edison-22z0xn, 4 commits). This page lists what went, what stays and why, a draft reply to App Review, and the steps Dinis runs on his Mac. Not built or tested: this container has no Swift toolchain.

**Written by:** cl-6.dev.ios@PrompTugal.dinis (https://claude.ai/code/session_016CrbJLabYaRPavZ26FmFHv), 3 Dec 2026, for the build 0.4.125 (680) that App Review rejected under Guideline 2.5.19. Apple's words: "We found the app contains a prepaid reading-credit balance with a card top-up payment flow outside in-app purchase." No new payment flow was added.

## 0. Read this first: what is checked and what is not

- **Not compiled.** This container is Linux with no Swift or Xcode. Every edit was made by hand and read back. The risk is a missed reference. A grep for every removed symbol (`LocalCredit`, `LocalTopUps`, `CreditBook`, `CreditKind`, `CreditChip`, `MeterConfig`, `PlacesCredit`, `BridgeMeterSource`, `BridgeCredit`, `offersAppTopUp`, `MeterStore`, `CreditStore`, `ReadingCredit`, `topUpRequested`, `creditMeter`, `readMeter`) finds nothing outside this brief and the older briefs. **Build it in CI before any submit** (step 1 below).
- Checked here: `python3 scripts/apps/check_apps.py` (OK), `website/build.py`, `website/validate.py` (165 pages OK) and `website/test_site.py` (70 tests OK).

## 1. What was removed

The App Store app is `news.promptugal.reader` (`Apps/PrompTugal`). It links PTLocal, PTPlaces, PTAgenda (which pulls PTWeb) and the others. The credit feature sat in four places.

| # | What | Paths | Commit |
| --- | --- | --- | --- |
| 1 | The native ledger and prices: `LocalCredit` (balance, charge, history), `CreditBook`, `CreditKind` (price list), `MeterConfig` (the site's meter prices and the £5.00 starting balance), `CreditViews` (balance chip, cost tag, "Reading credit" screen, "Where your credit goes") | `Packages/PTLocal/Sources/PTLocal/Credit/` (6 files, deleted) | 9d260ad |
| 2 | The StoreKit top-up: `LocalTopUps`, consumables `news.promptugal.reader.credit.5` and `.credit.20`, `Product.products`, `Transaction.updates`, `AppTransaction` | `Packages/PTLocal/Sources/PTLocal/Credit/LocalTopUps.swift` (deleted) | 9d260ad |
| 3 | The built-in copy of the site's price table | `Packages/PTLocal/Sources/PTLocal/Resources/billing-meter.json` (deleted) | 9d260ad |
| 4 | The hook the places reader used to charge and show a price | `Packages/PTPlaces/Sources/PTPlaces/PlacesCredit.swift` (deleted); charge and price calls removed from `PlaceDetailView.swift` and `Comments.swift` | 9d260ad |
| 5 | App wiring: `LocalCredit.start()`, `PlacesWiring.start()`, the hidden `local.credit` destination ("Reading credit", still reachable by a link), the balance chip on the Newsroom screen | `Apps/PrompTugal/PrompTugalApp.swift`, `Apps/PrompTugal/Shell/Destinations.swift`, `Apps/PrompTugal/Shell/PlacesWiring.swift`, `Packages/PTLocal/Sources/PTLocal/NewsroomCentreView.swift` | 9d260ad |
| 6 | Strings only the credit code used (59 in PTLocal, 2 in the app) | the two `Localizable.xcstrings` | 9d260ad |
| 7 | The web bridge's meter: ops `meter.topup` and `meter.pageChanged`, `BridgeMeterSource`, `BridgeCredit`, `offersAppTopUp`, `topUpRequested`, the scripts that read the page's balance and wrote App Store credit into it, the "Top up in the app" button | `Packages/PTWeb/Sources/PTWeb/Bridge/AppBridge.swift`, `BridgeScripts.swift`, `BridgeServices.swift` | 269f2c0 |
| 8 | The bridge services of the agenda package | `Packages/PTAgenda/Sources/PTAgenda/Schedule/AgendaBridgeServices.swift` (no `meter`, no `offersAppTopUp`); `Apps/PrompTugal/Shell/PublicFeatures.swift` | 269f2c0 |
| 9 | The StoreKit test file and its link in the Xcode schemes | `Apps/Team/Sources/Store/PrompTugal.storekit` (deleted); `StoreKitConfigurationFileReference` removed from `PrompTugal.xcscheme` and `Team.xcscheme`; `Team.xcodeproj/project.pbxproj` exception line | 269f2c0 |
| 10 | The Team app's own credit store (internal TestFlight only, hidden in Release, but shared the bridge) | `Apps/Team/Sources/Store/` (`CreditStore`, `MeterStore`, `ReadingCredit`, `ReadingCreditView`), `TeamFeatures.swift`, `TeamAgendaConformances.swift`, `Shell/Destinations.swift` | 269f2c0, dd76650 |
| 11 | Tests of the removed code, and tests that now say the credit is gone | `Packages/PTLocal/Tests/PTLocalTests/CreditTests.swift` (deleted), `Apps/Team/Tests/AppReviewTests.swift`, `DesignReviewTests.swift`, `Packages/PTWeb/Tests/PTWebTests/BridgeGateTests.swift`, `Apps/PrompTugal/PrompTugalTests/PrompTugalTests.swift`; dev tool `Tools/bridge-e2e/` | 9d260ad, 269f2c0 |
| 12 | Words about it on the product site and in the README: the feature `topup`, the supporter-tier sentence, two list items, the StoreKit paragraph | `website/features.json`, `website/pages/plans.html`, `website/pages/admin/overnight.html`, `website/pages/privacy.html`, `README.md` | f46c3ac |

No entitlement, Info.plist key or capability for payments existed (`PrompTugal.entitlements` holds time-sensitive notifications and an app group only). No third-party SDK is in the app (Apple's SDKs only), so there was none to remove. `import StoreKit` stays in `Apps/PrompTugal/Shell/ReviewPrompt.swift`: it asks for a rating (`SKStoreReviewController`) and sells nothing.

## 2. What stays, and why (Dinis to confirm)

1. **`CheckoutPolicy` and the page script `hideWebTopUp`** (PTWeb). They contain the words "stripe" and "top-up", but they are blocks, not a payment flow. `CheckoutPolicy` stops any web view in the app from opening Stripe, PayPal and other hosted checkouts and `promptugal.news/account/top-up.html`. `hideWebTopUp` hides the website's own payment controls on promptugal.news pages inside the app and says "Top-ups are not available in the PrompTugal app." Removing them would let the website's card top-up page load inside the app, which is the thing Apple objects to. If Apple's scan objects to the words alone, they can go too, but only together with a change on the website.
2. **The website still has the prepaid meter and the Stripe top-up, until the site moves.** cl-6.website reports that after promptugal.news moves to PrompTugal__News__Website (IaC #60, in flight) the live site has no meter, balance, price, account page, top-up or Stripe, and `/account/` and `/account/top-up.html` return 404. The app itself has no link or entry point to either path (checked by search at the sixth commit); the guard in `CheckoutPolicy` stays. The move landed on 4 Dec 2026 (maestro's report: IaC #60 merged as 162e114, checked by cl-6.homepage at 07:24 UTC), so the points below are history unless the live site changes. Before the move, this held: The app opens promptugal.news in web views. If a reviewer reaches a page that shows a balance or a "top up" link that the script does not hide, they can still see the flow. The clean fix is on the website: do not show the meter or any top-up link when the page is opened by the app (the app's user agent, or a `?app=1` flag). That is a change to the site repository, not to this one, and I have not made it.
3. **The Team app lost its credit store too.** It was internal-only and hidden in Release, but it shared the bridge code now removed. If Dinis wants credit back in Team only, it needs its own copy outside PTWeb.

## 3. Draft reply to App Review (for Dinis to send)

Reply in App Store Connect to the Guideline 2.5.19 message. Plain and factual. Do not say the finding was a misidentification: the code was in the binary, switched off in the store build, and one hidden screen was still reachable by link.

> Hello,
>
> Thank you for the review of PrompTugal.news (news.promptugal.reader), version 0.4.125.
>
> You are right that the build contained code for a prepaid reading-credit balance and a top-up flow. It was not offered to users in the App Store build: no screen listed it, and the top-up was switched off. But the code was still in the binary, and that is what the guideline is about.
>
> In the new build we have removed it entirely, not hidden it behind a setting. The reading-credit ledger and its price table, the StoreKit top-up code and product identifiers, the screen and balance chip, the hook that charged for reading, and the part of our web bridge that read or wrote a balance are all gone from the app's code, and so are the related strings and the StoreKit test file. The app uses no third-party SDK, so there was nothing to remove from one.
>
> The app now sells nothing and keeps no balance. It has no account, no in-app purchase and no payment flow. Web views inside the app refuse to open card-payment pages. The website the app shows, promptugal.news, has no payment flow either: it has no meter, balance, price, account page, top-up or card code. (Dinis: this is true as of 4 Dec 2026, 07:24 UTC. The maestro reports that the site move, IaC #60, merged as 162e114 and that cl-6.homepage checked all pages for no meter or payment code at that time. I have not checked the live site myself, so look at it once more on the day you send the reply, and drop the sentence if it is no longer true.)
>
> The new build is [version] ([build]). Thank you for the clear note.
>
> PrompTugal.news

Fill the version and build in step 5 below. Keep the reply short; do not mention internal tooling.

## 4. Build and submit steps

The container cannot build, sign or submit. Everything from step 1 to 6 runs on GitHub's Mac or on Dinis's Mac.

**Step 1: let CI build and test the branch first (recommended, about 40 minutes).** On GitHub, Actions, workflow "iOS", Run workflow, branch `claude/serene-edison-22z0xn`, `app` = `promptugal`, `quick` off. It builds and runs the unit tests on the iPhone and iPad simulators. If it is red, send the log's `error:` lines to cl-6.dev.ios and I will fix them. The workflow does not run on `claude/**` pushes by itself, so this costs nothing until Dinis dispatches it. Say the word in my session and I will start it.

**Step 2: choose the route.**

- **Route A, through CI (no Xcode needed).** Dinis tells me to merge the green commit into `dev` (the debrief's rule: `git merge <sha>`, no rebase, no force). `website.yml` tags `v0.4.134` (or the next number); `ios.yml` builds, tests, signs and uploads PrompTugal to TestFlight with version `0.4.134` and build = run number + 100. Then go to step 5.
- **Route B, in Xcode on Dinis's Mac.** Steps 3 and 4.

**Step 3 (route B): get the code and sign in.** `git fetch origin claude/serene-edison-22z0xn && git checkout claude/serene-edison-22z0xn`. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and put in his team ID. Use the newest stable Xcode 26.x (the CI picks the newest stable on the runner). Open `PrompTugal.xcworkspace`.

**Step 4 (route B): bump and archive.**
1. In Xcode, target PrompTugal, General: **Version** `0.4.125` (App Store Connect still has this version open after a rejection, so a new build can go under it) or a new `0.4.126`; **Build** must be higher than every build already uploaded. The submitted build was 680 and CI builds go up to run + 100, so use at least **701**, and check App Store Connect, TestFlight, PrompTugal, for the highest build first and go above it. The project file has `MARKETING_VERSION = 0.4.0` and `CURRENT_PROJECT_VERSION = 1`; CI overrides both, so set them in Xcode or pass them on the command line. Do not commit this bump to the branch.
2. Scheme PrompTugal, destination "Any iOS Device (arm64)", Product, Archive.
3. Organizer, the new archive, Validate App, then Distribute App, App Store Connect, Upload.

**Step 5: wait for processing.** App Store Connect, TestFlight, PrompTugal: the build shows "Ready to Submit". Open it on a phone through TestFlight and look for a "Reading credit" row in More (there must be none) and a price on a town's "Our articles" row (there must be none).

**Step 6: submit.**
- In App Store Connect, the app's version page (0.4.125, "Rejected"): under Build, remove the old one and select the new build. Leave the listing alone (the debrief's rule: do not change it without Dinis's word).
- Reply to the review message with the text in section 3, filled in with the version and build. Then Resubmit to App Review.
- Or by workflow: Actions, "iOS App Store submit", `version` and `build` as uploaded, `confirm` off for a dry run, then on. The reply still goes by hand in App Store Connect.

## 5. Open items for Dinis

1. Say "go" in my session to dispatch the CI build of this branch (step 1), and to merge it to `dev` for route A.
2. Decide about section 2: the website meter, and whether the words in `CheckoutPolicy` may stay.
3. The consumables `news.promptugal.reader.credit.5` and `.credit.20` in App Store Connect (if they were ever created) can be deleted. The debrief says they waited on him. Nothing in the app uses them now.
4. `scripts/testflight/review-notes.txt` already says "NO PURCHASES", which is now true of the code as well.
