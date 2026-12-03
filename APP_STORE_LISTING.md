# MEDI: App Store listing draft

Everything to paste into App Store Connect for version 1.0. Character counts are checked against Apple's limits. Fields marked **(You)** need your own details or a choice.

## App information

| Field | Value |
|---|---|
| **Name** (30 max) | `MEDI: Pill Alarm & Reminder` (27) |
| **Subtitle** (30 max) | `Scan the label. Get reminded.` (29) |
| **Primary language** | English (U.S.) |
| **Bundle ID** | `com.emmagelman.medi` (register it under the paid team in Phase 1) |
| **SKU** | `medi-ios-1` (only you see it; any unique text works) |
| **Primary category** | Medical |
| **Secondary category** | Health & Fitness |
| **Content rights** | No third-party content. The example labels are made up and drawn for the app. |
| **Copyright** | `2026 <your legal name>` **(You)** |

**Why not just "MEDI":** an App Store search on December 2, 2026 found an app already named **Medi** (Med Transit Systems LLC, Travel). App Store names must be unique, so plain "MEDI" will almost certainly be refused. The name under the icon on the home screen stays **MEDI**, because that comes from the app itself, not the listing.

Other names, if the first one is taken when you reserve it:
- `MEDI: Medication Alarm` (22)
- `MEDI Pill Box` (13)
- `MEDI: Pill Reminder & Scanner` (29)

Avoid `Medi – medicine & pill tracker`, which is another app's name.

## Version 1.0 page

### Promotional text (170 max; you can change it any time without a review)

```
Point your camera at the label and MEDI fills in your medicine. Then it rings like an alarm, even on Silent, until you've taken your dose.
```
(138)

### Description (4,000 max)

```
MEDI makes sure you take your medicine on time.

Point your camera at a prescription label and MEDI reads the name, dose, schedule, expiry date and prescriber for you. Check what it found, tap Add to Pillbox, and you're done. No typing, no account.

REMINDERS YOU CAN'T MISS
• Each dose rings like an alarm. It fills the Lock Screen, rings even on Silent, and shows on Apple Watch.
• Backup notifications keep coming until you confirm.
• Sliding the alarm away doesn't skip your dose. MEDI opens a screen that stays until you tap "I took it" or snooze.
• Snoozing never goes past the end of that part of the day, so a morning dose doesn't drift into the evening.

SCAN THE LABEL
• Live scanning reads the label as you slowly turn the bottle.
• Or pick photos of the label from your library.
• Every field can be fixed with a tap before you save.

YOUR PILL BOX
• See every medicine at a glance, laid out like a real pill box.
• Compartments turn orange when a bottle expires within a week and red once it has expired.
• A daily summary shows each dose and whether you've taken it.

REFILLS AND PROVIDERS
• Keep your doctors and pharmacies in one place.
• Running low or out of date? MEDI writes the refill request. You choose Text or Email, add who it goes to, and press Send yourself.

SIMPLE AND PRIVATE
• Large, clear text that grows with your iPhone's text size, and VoiceOver support.
• No account and no sign-up.
• Your medicines stay on your iPhone. MEDI has no servers, no ads and no tracking.

FREE AND MEDI UNLIMITED
Your first 3 medicines are free, forever, with every feature. MEDI Unlimited is a $2.99 monthly subscription for adding more. If it ends, every medicine you've already added keeps all its reminders.

Payment is charged to your Apple Account when you confirm the purchase. The subscription renews automatically unless you turn it off at least 24 hours before the end of the current period. Manage or cancel it any time in your iPhone's Settings.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://emmagelman-alt.github.io/15-113-portoflio/medi/privacy.html

MEDI is a reminder tool, not medical advice. Always check details against your label, and ask your pharmacist or doctor if you're unsure.
```

### Keywords (100 max, commas with no spaces; words already in the name and subtitle are left out)

```
medication,medicine,meds,tracker,prescription,refill,expiration,pillbox,schedule,vitamin,tablet,rx
```
(98)

### URLs

| Field | Value |
|---|---|
| **Support URL** | https://emmagelman-alt.github.io/15-113-portoflio/medi/support.html |
| **Marketing URL** (optional) | leave blank, or https://emmagelman-alt.github.io/15-113-portoflio/medi/ |
| **Privacy Policy URL** | https://emmagelman-alt.github.io/15-113-portoflio/medi/privacy.html |

### Screenshots

In `design/app-store-screenshots/`, 1320 × 2868 PNG with no transparency, for the **6.9-inch iPhone** slot. App Store Connect scales them down for the smaller iPhone sizes. Upload them in this order; the first three show in search results.

1. `01-take.png`: "A reminder that stays until you take it"
2. `02-home.png`: "Every dose today, at a glance"
3. `03-scan.png`: "Scan the label. Check it. Done."
4. `04-pillbox.png`: "Your pill box, with expiry warnings"
5. `05-settings.png`: "Rings like an alarm, even on Silent"
6. `06-welcome.png`: "No account. Your meds stay on your iPhone"

The uncaptioned originals are in `raw/`. Every screen uses made-up demo data. The app is iPhone-only, so no iPad screenshots are needed.

## App Privacy

- **Data collection:** "No, we do not collect data from this app."
- **Why that's true:** Apple counts data as collected only when it leaves the device. MEDI stores everything on the iPhone with SwiftData. It has no server, analytics, ads or third-party code. A refill message goes through Apple's own Messages or Mail screen, and only when the person presses Send.
- **Privacy manifest:** `PillBox/PrivacyInfo.xcprivacy`, already in the app.

## Age rating

Answer Apple's questionnaire honestly; Apple calculates the rating. The expected answers are **None** or **No** throughout, which should give **4+**:
- No violence, mature themes, gambling, contests or user-generated content.
- No web browsing inside the app. The links open Safari.
- No in-app chat. The refill message uses Apple's Messages or Mail screen.
- **Medical or treatment information:** MEDI shows only what is on the person's own label. It gives no advice, diagnosis or dosing guidance. If the questionnaire asks whether the app provides medical or treatment information, choose the lowest level that's honest, and add the disclaimer line to the review notes.

## Subscription (In-App Purchases and Subscriptions → Subscriptions)

| Field | Value |
|---|---|
| **Subscription group** | MEDI Unlimited |
| **Reference name** (only you see it) | MEDI Unlimited Monthly |
| **Product ID** | `medi.unlimited.monthly` (must match the app exactly) |
| **Duration** | 1 month |
| **Price** | $2.99 (U.S.), with Apple's matching prices elsewhere |
| **Display name** | MEDI Unlimited |
| **Description** (45 max) | `Add more than 3 medicines` (25) |
| **Review screenshot** | The paywall, from a phone signed in to the sandbox account once the product exists |
| **Review notes** | "Adding a fourth medicine opens the paywall. Medicines already added keep their reminders whether or not the subscription is active." |

Submit the subscription together with version 1.0. Apple reviews the first subscription alongside the app.

## App Review information

**Sign-in required:** No.

**Contact:** your name, phone and email **(You)**. App Review uses them only to reach you.

**Notes** (4,000 max):

```
MEDI is a medication reminder. It has no account, no server and no analytics: every medicine is stored only on the device, and nothing is sent anywhere except a refill text or email that the person writes and sends themselves.

Trying it without a prescription bottle:
1. Tap START, then allow alarms and notifications.
2. Tap the + tab, then "Try an example label", and pick any label. MEDI reads it and shows what it found.
3. Tap ADD TO PILLBOX, then DONE. The medicine now has a compartment in the Pill box tab.

Hearing an alarm:
Open the Settings tab and tap "Test reminder", then lock the phone. It rings a minute later. Sliding to stop opens the dose screen, which stays until you tap "I took it" or Snooze.

Why AlarmKit: a medication reminder has to ring through Silent mode and Focus, and stay until the dose is confirmed. Normal notifications are also scheduled as a backup.

Subscription: the first 3 medicines are free with every feature. MEDI Unlimited ($2.99 a month) only allows adding a fourth medicine or more, and can be tested with your sandbox account. When it ends, medicines already added keep all their reminders.

Camera: used only to read the medicine label, on the device. A photo of the label is kept with that medicine on the device so the person can compare it later, and is never sent anywhere.

MEDI is a reminder tool, not medical advice. It shows only what is printed on the person's own label.
```

**Attachments:** the example label images from `design/sample-labels/`, so a reviewer can also test scanning by pointing the camera at a second screen.

## Pricing and availability

- **Price:** Free (with the in-app subscription).
- **Countries:** all except the EU storefronts, unless you decide to give trader details (see "Decisions" in `APP_STORE_PLAN.md`) **(You)**.
- **Release:** "Manually release this version".
