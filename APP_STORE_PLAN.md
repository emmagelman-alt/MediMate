# MEDI: plan for the App Store

The goal: turn the hackathon app into a version 1.0 that real people can download, that never misses a dose, and that passes App Review on the first or second try.

Each step says who does it: **You** for things only the account holder can do (paying Apple, verifying identity, signing in, uploading), **Claude** for code and drafts.

## Where the app stands (November 30, 2026)

**Already in good shape**
- The whole flow works: scan → confirm → pill box → alarm → take screen → snooze.
- 50 unit tests (`PillBoxTests`) and 2 UI tests (`PillBoxUITests`) pass on the iPhone 17 simulator, as of December 2. The 2 StoreKit tests skip when run from Terminal (see Phase 3b).
- 4 unit tests are marked as known issues (#2, #21, #22, #32): they pass only because the gap they check is still there. All four are planned for version 1.1.
- The App Store icon is 1024 × 1024 with no transparency.
- The app is iPhone-only, its category is set to Medical, and it's version 1.0 (build 1).
- No server, account, analytics or third-party code, so the privacy label can say "Data Not Collected".

**What blocks shipping today**
1. **The signing team is a free Personal Team.** It can install on your phone, but it can't upload to App Store Connect or TestFlight. That needs the paid Apple Developer Program ($99 a year).
2. ~~**18 known bugs in the test suite.**~~ Fixed on November 30 (Phase 2). Reminders now cover a full week.
3. **Missing App Store pieces:**
   - a privacy manifest
   - a privacy policy, linked both in the listing and in the app
   - the export-compliance setting
   - the final bundle ID (the name is decided: MEDI)
   - developer tools (Demo, launch options) that real users would see
   - a medical disclaimer

## Decisions to make first

| Decision | Recommendation | Why it matters |
|---|---|---|
| **Account type: individual or organization** | Enroll as an **individual**. Say in the review notes that nothing leaves the phone. If Apple rejects under 5.1.1(ix), switch to an organization. | [Guideline 5.1.1(ix)](https://developer.apple.com/app-store/review/guidelines/) says healthcare apps that require sensitive information should come from a legal entity, not an individual. MEDI collects nothing (Apple counts on-device-only data as not collected), which is the case for an individual account. An organization needs a real legal entity, such as an LLC, plus a free D-U-N-S Number, and takes weeks. |
| **The name** | **Decided: MEDI.** The home screen and permission prompts already say MEDI. If "MEDI" alone is taken on the App Store, add a short descriptor to the store name only, such as "MEDI: Pill Reminder". The name under the icon stays MEDI. | App Store names must be unique and 30 characters at most. Reserving the name in App Store Connect is the real availability check. |
| **Bundle ID** | `com.emmagelman.medi`, registered under the paid team. | It can never change after release. **Done on December 3, 2026:** the project uses it now. The test targets are `com.emmagelman.mediTests` and `com.emmagelman.mediUITests`. |
| **Price** | **Decided (November 30): freemium.** Up to 3 medicines are free forever, with every feature. A fourth medicine or more needs **MEDI Unlimited**, an auto-renewing subscription at **$2.99 a month** (lowered from $3.99 on November 30). No free trial for now. One can be added later in App Store Connect as an introductory offer, with no code change. No ads or analytics. | Needs the Paid Apps Agreement, tax forms and banking in App Store Connect, plus a StoreKit paywall (Phase 3b). Payments go through Apple, so the privacy label can still say "Data Not Collected". |
| **What happens when a subscription ends** | Every medicine already added **keeps all its reminders**, and can still be edited, refilled with a new bottle or deleted. Only adding another new medicine needs the subscription again, while there are 3 or more. | A reminder app that goes quiet when a payment lapses could cause a missed dose. |
| **App Store Small Business Program** | Enroll. It's a separate free application. | Apple keeps 15% instead of 30%, so you get roughly $2.54 of each $2.99 before taxes. |
| **Selling in the EU** | Start without EU storefronts, or decide to publish an address. | Anyone selling in the EU must give [trader status](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/). Your address (a P.O. Box is allowed), phone number and email then appear on the EU product page. |
| **Your teammates** | Get their OK to publish it under your name, and credit them in the listing. | It was a team hackathon project, and it will now earn money. |

## Phase 1: accounts (You, about 1–3 days)

1. Join the [Apple Developer Program](https://developer.apple.com/programs/enroll/) as an individual ($99 a year). Apple verifies your identity, often through the Apple Developer app on your iPhone.
2. In Xcode → Settings → Accounts, check that the paid team appears next to your Personal Team. **Done December 3, 2026.** It's called "EMMA ANKE GELMAN" (Developer Team). It kept the Personal Team's team ID, `376TUUJ2PM`, so the project's team setting didn't need to change.
3. In [App Store Connect](https://appstoreconnect.apple.com), create the app record: name, primary language English, the final bundle ID, and a SKU, which can be any internal code such as `medi-1`. **Done December 3, 2026:** "MEDI: Pill Alarm & Reminder", bundle ID `com.emmagelman.medi`, version 1.0 waiting in Prepare for Submission. The page showed English (U.K.); check the primary language under App Information and switch it to English (U.S.) if needed, since the listing uses U.S. spelling.
4. **Business → Agreements:** accept the **Paid Apps Agreement**, then fill in the tax forms (a W-9 in the US) and your bank account. A subscription can't be sold until all three are active. **Done December 6, 2026:** Apple approved the agreement, tax and banking.
5. Apply for the [App Store Small Business Program](https://developer.apple.com/app-store/small-business-program/).
6. **Set up the subscription** (app record → Subscriptions):
   - a subscription group named "MEDI Unlimited"
   - one auto-renewable subscription: product ID **`medi.unlimited.monthly`** (the code and `Config/MEDI.storekit` already use it), 1 month, $2.99 (USD), display name "MEDI Unlimited", description "Add more than 3 medicines"
   - no introductory offer, unless you decide to add a free trial later
   - **Done December 6, 2026**, with the review screenshot (`design/app-store-screenshots/subscription-review.png`) under Review Information. Apple reviews it with the first app version, so it's added to version 1.0 when that's submitted.
7. **Sandbox tester:** Users and Access → Sandbox. Create one test Apple Account for trying purchases without being charged.
8. Choose whether to give EU trader status or leave EU storefronts out (see the decisions above). Also leave **China mainland** out in Pricing and Availability: selling there needs an ICP filing number, a security assessment and an AI-generated content declaration, which App Store Connect flagged on the new app page.
9. ~~Tell Claude the new team ID and bundle ID, so the project can switch to them.~~ Done December 3, 2026: the project uses `com.emmagelman.medi` under the paid team.

## Phase 2: safety fixes (Claude, about a week)

Each fix turns one known-issue test into a real pass, so the test suite shows the progress.

**Status: done on November 30, 2026.** Every finding in the table below now passes its test. How some fixes ended up:
- **#26:** doses that don't fit are spread through the day, and the medicine's page warns that they're closer than the label allows.
- **#24:** once a dose's part of the day is over, there's no snooze. The take screen offers **Close for now** instead, so no one has to tap "I took it" just to get past it.
- **#30:** the health profile moved to a file that iOS encrypts while the phone is locked. The setting is **Settings → Privacy → Hide medicine names**.
  - **Finished on December 6, 2026:**
    - **Everything is encrypted while the phone is locked.** That covers medicines, Rx numbers, label photos, dose history and the profile.
    - **The name moved out of UserDefaults** and into the protected profile file.
    - **There's an optional lock**, under **Settings → Privacy → Lock with Face ID**.
    - **Taken on the alarm still works on a locked phone.** The press is kept with only the dose time, and the dose is recorded when the phone is unlocked.
- **#5:** errors are explained in the app. Since December 2, a denied camera also shows an **Open Settings** button that goes straight to MEDI's page in the Settings app. (Checked in the simulator with the debug-only `-cameraDenied` launch option, because the simulator has no camera.)
- **#31** was fixed too.

Still to check on a real iPhone: that AlarmKit accepts a full week of alarms (about 30–55 for a typical list).

**Must fix before anyone else uses it**

| Finding | Problem | Fix |
|---|---|---|
| #12 | Alarms are set only for today and tomorrow. | Schedule at least 7 days ahead, refresh every time the app opens or a dose is confirmed, and send a "Open MEDI to keep your reminders on" notice before the schedule runs out. |
| #14 | iOS keeps at most 64 pending notifications. With 8 backup reminders per dose plus expiry warnings, some get dropped without warning. | One shared budget that keeps the nearest doses and the expiry warnings. |
| #26 | The hours-apart rule drops doses that would land after 11:59 PM. | Keep them, or move them and tell the person. |
| #24 | Snoozing an overdue dose can push it into the next part of the day. | Keep snoozes inside the dose's part of the day, as the spec says. |
| DST test | On daylight-saving change days, an 8 AM dose rings at 7 or 9. | Build dose times from calendar components, not minutes after midnight. |
| #17, #28 | Saving errors are ignored. A failed "I took it" still clears the alarm. | Check every save, and only clear reminders after the save works. |
| #29 | If the database can't open, the app crashes on every launch. | A recovery screen, instead of `fatalError`. |
| #15 | The backup reminder uses the critical-alert sound without Apple's permission. | Use the normal sound for 1.0. AlarmKit already breaks through Silent and Focus. Apple's Critical Alerts entitlement can be requested later. |
| #7, #8 | Weekly medicines get the scan day as their weekday, and impossible dates like February 31 are accepted. | Ask for the day, and reject impossible dates. |
| #30 | Lock-screen notifications show medicine names to anyone holding the phone, and the health profile sits in plain UserDefaults. | Add a "Hide medicine names on the Lock Screen" setting, and move the health profile into the protected database. |
| #5 | Camera, photo and text-reading errors are thrown away, so a denied camera shows a blank screen. | Explain what went wrong and link to Settings. |
| #33 | The name under the icon and the permission messages still say PillBox. | Use the final name everywhere. |

**Can wait for version 1.1**
- the Apple Watch app (#2)
- keeping every label photo (#21)
- the prescriber notification switches (#22)
- one code cleanup (#32)

## Phase 3: App Store requirements (Claude, about 3–4 days)

- [x] **Final identity:** bundle ID `com.emmagelman.medi`, paid team `376TUUJ2PM`, version 1.0 (1). The name (MEDI) is done.
- [x] **Privacy manifest** (`PillBox/PrivacyInfo.xcprivacy`): no tracking, no data collected, and the UserDefaults reason code CA92.1. Without it, App Store Connect flags the upload. Checked: it's in the built app.
- [x] **Export compliance:** `ITSAppUsesNonExemptEncryption = NO` is in `Config/PillBox-Info.plist`, so uploads don't stop to ask.
- [x] **Hide developer tools in release builds:** the Demo card's **Load demo medications**, `-screen`, `-seedDemoData` and `-inMemory` are behind `#if DEBUG`. Checked with a Release build: it ignores all three options, and the demo loader isn't in it. **Test reminder** stays for users, and **Delete all data** moved to Settings → Privacy (it now clears the name too). **Try a sample label** is now **Try an example label**, so reviewers and new users can try scanning without a bottle.
- [x] **Medical disclaimer** under START on the welcome screen and in the new **Settings → About MEDI** card (`Medi.disclaimer`), which also links the privacy policy, support page and terms of use and shows the version.
- [x] **Privacy policy and support pages** on your portfolio site (`medi/privacy.html`, `medi/support.html`), linked from Settings, with emma.gelman@icloud.com as the contact. Live since December 2, 2026. [Apple requires](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/) the policy in the listing and inside the app.
- [x] **A versioned database.** `MediSchemaV1` and `MediMigrationPlan` (`PillBox/Models/MediSchema.swift`) open the store. `SchemaTests` checks that a store saved by an earlier, unversioned build still opens with everything in it. The file explains how to add V2.
- [x] **Accessibility.** Karla text now grows with the iPhone's Text Size setting, up to the first accessibility size (`mediTextSizeLimit()`, also applied to every sheet, since sheets don't inherit it). Checked Home, Pill box, Profile, Settings and the take screen at the largest sizes: Settings rows put the control under the title, and the take screen's header wraps. The welcome screen keeps its drawn size. VoiceOver: the take screen reads its header as one heading and each medicine as one item, and the pill box card closes with the two-finger scrub.
  **Colour contrast**, measured on December 2 against WCAG AA (4.5:1 for text, 3:1 for large text). Every failure was fixed:
  - The selected day's number: now dark ink on orange (7.8:1). It was white, at 2.1:1.
  - Instructions like "Take with food", low-stock lines and expiry text: these used the system orange, yellow and green (about 2.2:1, and 1.1:1 for yellow). They now use darker shades, `Medi.warningText`, `expiringText` and `successText`, at 4.5:1 or more on white, on the blush background and on their own chip tint.
  - The take screen's header: dark ink on the morning and afternoon colours, white on evening and night. The colour now stays solid behind the header, and evening is a slightly deeper purple.
  - **I took it:** a deeper green (5.4:1), up from the system green's 2.2:1. **Snooze** is ink on a light tint.

  Left as they are: Apple's grey secondary text (about 3.4:1, the iOS standard), and the day-part icons, which always sit beside their names.
- [x] **iPad check.** Ran on the iPad Air 11-inch simulator in iPhone compatibility mode: welcome, the permission prompt and Home all work.

## Phase 3b: the subscription (Claude, about 3–4 days)

- [x] **StoreKit 2:** loads `medi.unlimited.monthly`, listens for transaction updates, and checks `Transaction.currentEntitlements` at launch, so a renewal or cancellation made anywhere shows up in the app.
- [x] **Paywall** built on Apple's `SubscriptionStoreView`. It shows:
  - the price and the renewal period
  - "renews automatically, cancel anytime in Settings"
  - **Restore Purchases**
  - links to the Terms of Use (Apple's standard EULA) and the privacy policy

  [Guideline 3.1.2](https://developer.apple.com/app-store/review/guidelines/) rejections usually come from missing one of these.
- [x] **When it appears:** only when someone adds a new medicine while they already have 3 or more. A new bottle of a medicine that's already in the pill box is always free. It never interrupts a dose.
- [x] **Nothing else is locked.** Alarms, the take screen, "I took it", editing, expiry warnings and refill messages work for everyone.
- [x] **MEDI Unlimited** in Settings: whether it's on, Subscribe, Restore Purchases and Manage Subscription (Apple's `manageSubscriptionsSheet`).
- [x] **Offline:** the last known subscription state is remembered, so an iPhone without signal can still add medicines.
- [x] **A StoreKit configuration file** (`Config/MEDI.storekit`) with the same product. The PillBox scheme is set to use it when run from Xcode, so purchases, renewals, cancellations and refunds can be tried in the simulator with no account (Xcode → Debug → StoreKit → Manage Transactions). Still to confirm in Xcode: Product → Scheme → Edit Scheme → Run → Options shows `MEDI.storekit`.
- [x] **Tests** for the limit (`SubscriptionTests`), and for buying, expiring and refunding through the StoreKit test file.
- [ ] **Run the two StoreKit tests from Xcode** (Product → Test). Since iOS 26.5 the simulator won't load a StoreKit test file when tests run from Terminal with `xcodebuild` ([Apple forums](https://developer.apple.com/forums/thread/826971)), so there they skip instead of failing.
- [x] **A review screenshot of the paywall** for the App Store Connect product from Phase 1. Added December 6, 2026.
- [x] **The privacy policy page** the paywall links to (`medi/privacy.html`, Phase 3) is live.

## Phase 4: testing

### 4a. Automated (Claude)
- [x] All 18 known-issue tests pass for real.
- [x] New tests for:
  - the 7-day schedule and the notification budget
  - daylight saving (`SchedulerTests`)
  - time zone changes, month ends and February 29 (`DateEdgeTests`, December 2)
  - a dose confirmed twice (`ExpiryAndPersistenceTests`)
- [x] UI tests of the main path (`PillBoxUITests`, December 2).
  - One goes welcome → START → + → Try an example label → ADD TO PILLBOX → the pill box → Settings → Test reminder.
  - The other taps **I took it** on the take screen and checks that it closes.
- [ ] Every change runs the whole suite before it's committed (ongoing).

**Known limit, found by the time zone tests:** AlarmKit alarms are set for an exact moment. If someone changes time zone and doesn't open MEDI, an alarm still rings at the old moment (8:00 AM in New York rings at 5:00 AM in Los Angeles). The backup notifications follow the new local time, and opening MEDI resets every alarm. Possible fix for 1.1: switch to AlarmKit's time-of-day schedules.

### 4b. On real iPhones (You, with Claude's checklist)

**Phones:** your iPhone 16 Pro, plus one small-screen iPhone and one Pro Max if you can borrow them, all on the latest iOS 26.

**Alarm situations:**
- [ ] phone locked
- [ ] in another app
- [ ] MEDI open
- [ ] Silent on, a Focus on, Low Power Mode on
- [ ] MEDI force-quit
- [ ] phone restarted
- [ ] MEDI not opened for 3+ days
- [ ] two medicines due at the same time
- [ ] snooze to the end of the part of the day
- [ ] the time zone changed by hand (expect the known limit in 4a until MEDI is opened)
- [ ] alarm, notification and camera permission each denied

**Scanning:**
- [ ] 10 or more real bottles from different pharmacies: round and flat labels, glare, dim light, and photos from the library
- [ ] note which fields come out wrong
- [ ] keep real label photos off GitHub

**Data:**
- [ ] installing a new build keeps everything
- [ ] deleting the app erases everything
- [ ] restoring the phone from a backup brings it back

**Apple Watch:**
- [ ] a paired watch shows the alarm

**Accessibility:**
- [ ] the largest text size
- [ ] VoiceOver through a whole dose

**Subscription**, with the sandbox tester account (iPhone Settings → Developer → Sandbox Apple Account). Sandbox renewals are sped up, so a month passes in minutes.
- [ ] add 3 medicines free, then see the paywall on the fourth
- [ ] subscribe, add a fourth and fifth, then let the subscription end: all five still ring, and a new bottle of one of them can still be added
- [ ] subscribe, cancel, and stay subscribed until the period ends
- [ ] Restore Purchases on a second device, or after deleting the app
- [ ] a billing failure
- [ ] Ask to Buy on a child account

### 4c. TestFlight beta (You, about 2 weeks)
1. In Xcode: **Product → Archive → Distribute App → App Store Connect → Upload**. The build appears in TestFlight after processing. **First build uploaded December 23, 2026:** version 1.0 (1), from commit `0dbabff`. The next upload needs build number 2.
2. **Internal testers:** up to 100 people added to your App Store Connect team. There's no review.
3. **External testers:** up to 10,000, invited by email or public link. The first build goes through a short Beta App Review.
4. **Who to recruit:** 5–15 people who take daily medicine, including at least two older adults. Ask them to use it for real for two weeks and send feedback from inside TestFlight. Crashes appear in Xcode → Window → Organizer.
5. **Ready to submit when:**
   - no crashes
   - no missed or late alarms reported in two weeks
   - every scanned field is either right or easy to fix

## Phase 5: the App Store listing (Claude drafts, You enter it)

**Drafted on December 2:** every field is written out, with lengths checked, in `APP_STORE_LISTING.md`. The six captioned screenshots are in `design/app-store-screenshots/`. One finding: an app called **Medi** already exists (a travel app), so the store name in the draft is **MEDI: Pill Alarm & Reminder**, and the name under the icon stays MEDI.

- **Name** (30 characters at most), **subtitle** (30 at most), **description**, **keywords** (100 characters at most), **promotional text**.
- **Support URL** and **privacy policy URL:** the two portfolio pages from Phase 3.
- **Category:** Medical, which the project already uses. Health & Fitness is the second choice.
- **Age rating:** Apple's [new questionnaire](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/) asks about medical and treatment information. Answer honestly; Apple calculates the rating.
- **App Privacy:** "No, we do not collect data from this app."
- **Screenshots:** from the iPhone 17 Pro Max simulator, 1320 × 2868 for the 6.9-inch slot, captioned like the portfolio walkthrough, up to 10. App Store Connect marks which slots are [required](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/).
- **Subscription listing:** the subscription's display name and description, plus a screenshot of the paywall for App Review. Submit it together with version 1.0, because the first subscription has to be reviewed alongside the app.
- **Terms of Use link** in the app description, such as Apple's standard EULA, since reviewers check the description as well as the app.
- **Review notes**, the most important field for this app:
  - No account is needed. The subscription can be tested with App Review's own sandbox account.
  - The first 3 medicines are free with every feature. The subscription only allows adding more. Alarms for medicines already added keep working without it.
  - To try scanning without a bottle, tap **+ → Try an example label**. Attach the example label images too.
  - To hear an alarm: open the **Settings** tab and tap **Test reminder**, then lock the phone. It rings a minute later.
  - Why AlarmKit: a medication alarm has to ring through Silent and Focus.
  - All data stays on the device. Nothing is sent anywhere except a refill text or email that the person sends themselves.

## Phase 6: submit (You)

1. Pick the tested build, fill in the listing, choose **Manually release this version**, and submit.
2. Review usually takes a day or two. Answer any questions in App Store Connect.
3. **Likely rejection reasons, and the fix ready for each:**
   - 5.1.1(ix), the individual account: switch to an organization, or appeal with the "no data collected" explanation.
   - 2.1, a crash or something the reviewer couldn't test: better review notes and the example labels.
   - 5.1.1, a missing in-app privacy policy link: it's in Settings.
   - 2.3, metadata: screenshots that match the app.
   - 3.1.2, the subscription: the paywall is missing the price, length, renewal terms, Restore, or the Terms and Privacy links, or the description lacks the Terms of Use link.
4. After approval, release it. Then watch the Organizer for crashes and read the reviews.

## Rough timeline

| Week | Work |
|---|---|
| 1 | Enroll, then the agreements, tax and banking (You). Safety fixes (Claude). |
| 2 | App Store requirements and the subscription (Claude). Set up the product in App Store Connect (You). |
| 3 | Automated tests (Claude). Device and sandbox purchase testing (You). |
| 4–5 | TestFlight beta (You and testers). Fixes from feedback (Claude). |
| 6 | Listing and screenshots. Submit the app and the subscription together. |

## Sources
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (5.1.1(ix), 2.1, 2.4.1)
- [Health and fitness apps](https://developer.apple.com/health-fitness/)
- [Apple Developer Program enrollment](https://developer.apple.com/programs/enroll/) and [D-U-N-S Numbers](https://developer.apple.com/help/account/membership/D-U-N-S/)
- [Upcoming requirements](https://developer.apple.com/news/upcoming-requirements/): uploads must be built with Xcode 26 and the iOS 26 SDK, which MEDI already uses
- [Manage app privacy](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/) and [App Privacy Details](https://developer.apple.com/app-store/app-privacy-details/)
- [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/)
- [Age ratings](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/)
- [AlarmKit FAQ](https://developer.apple.com/forums/thread/797158) (Apple Developer Forums)
- [App Store Small Business Program](https://developer.apple.com/app-store/small-business-program/)
- [EU Digital Services Act trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/)
- Subscription disclosure rules: [Schedule 2](https://developer.apple.com/support/downloads/terms/schedules/Schedule-2-and-3-English.pdf) and a [3.1.2 rejection thread](https://developer.apple.com/forums/thread/813493)
