import AlarmKit
import StoreKit
import SwiftData
import SwiftUI
import UserNotifications

/// The Settings tab, the fifth item in the bottom bar. Built from the same large white cards and rows as Profile.
struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @AppStorage("hideMedicationNames") private var hideMedicationNames = false
    @State private var times: [DayPart: Date] = [:]
    @State private var editingTime: DayPart?
    @State private var alarmState = AlarmManager.shared.authorizationState
    @State private var notificationsOn = false
    @State private var testScheduled = false
    @State private var confirmWipe = false
    @State private var showPaywall = false
    @State private var showManageSubscription = false
    @State private var restoreMessage: String?
    @Query private var meds: [Medication]
    private let subscription = Subscription.shared

    var body: some View {
        // Laid out like Home, so the title sits in the same place when switching tabs.
        GeometryReader { geo in
            VStack(spacing: 0) {
                HomeHeader(title: "SETTINGS", topInset: geo.safeAreaInsets.top)
                cards
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(edges: .top)
        }
        .background(MediBackground())
    }

    private var cards: some View {
        ScrollView {
            // No name card: the name is on the Profile tab, under "Edit my profile".
            VStack(spacing: 20) {
                reminderTimesCard
                remindersCard
                unlimitedCard
                privacyCard
                aboutCard
                #if DEBUG
                demoCard
                #endif
            }
            .padding(.horizontal, 20)
            .padding(.top, 2)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.interactively)
        .sheet(item: $editingTime) { part in
            ReminderTimeSheet(part: part, time: binding(for: part))
                .mediTextSizeLimit()
        }
        .sheet(isPresented: $showPaywall) { UnlimitedPaywall().mediTextSizeLimit() }
        .manageSubscriptionsSheet(isPresented: $showManageSubscription)
        .alert("Restore purchases", isPresented: Binding(get: { restoreMessage != nil }, set: { if !$0 { restoreMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(restoreMessage ?? "")
        }
        .onChange(of: hideMedicationNames) {
            Task { await ReminderService.shared.rescheduleAll(context: context) }
        }
        .task { await refresh() }
        .confirmationDialog("Delete all medications and history?", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("Delete everything", role: .destructive) {
                DemoData.wipe(context)
                router.tab = .today
            }
        }
        // Leaving the tab sets the alarms again with any new reminder times.
        .onDisappear { Task { await ReminderService.shared.rescheduleAll(context: context) } }
    }

    // MARK: Cards

    private var reminderTimesCard: some View {
        InfoCard(title: "Reminder times") {
            note("Meds set to a part of the day remind you at these times. You can also set exact times on any medication.")
            ForEach(Array(DayPart.allCases.enumerated()), id: \.element) { i, part in
                Button { editingTime = part } label: {
                    InfoRow(title: part.title, first: i == 0, icon: part.symbol, iconColor: part.color) {
                        Text(ClockText.format(minutes: ClockText.minutes(of: binding(for: part).wrappedValue)))
                            .font(.karla(21, .bold))
                            .foregroundStyle(Medi.ink)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            // One width for every time, so the four pills line up.
                            .frame(minWidth: 124)
                            .padding(.vertical, 10)
                            .background(Medi.well, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
                .buttonStyle(.plain)
                .accessibilityHint("Changes the \(part.title.lowercased()) reminder time")
            }
        }
    }

    private var remindersCard: some View {
        InfoCard(title: "Reminders") {
            InfoRow(title: "Lock Screen alarms", detail: "Full-screen, rings on Silent, shows on Apple Watch", first: true, compactTrailing: true) {
                status(alarmState == .authorized)
            }
            InfoRow(title: "Notifications", detail: "Backup reminders until you confirm", compactTrailing: true) {
                status(notificationsOn)
            }
            if alarmState != .authorized || !notificationsOn {
                MediButton(title: "Turn on reminders", style: .go, width: 280, fontSize: 24) {
                    Task {
                        await ReminderService.shared.requestPermissions()
                        await refresh()
                        if alarmState == .denied || !notificationsOn, let url = URL(string: UIApplication.openSettingsURLString) {
                            await UIApplication.shared.open(url)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            Button {
                Task {
                    await ReminderService.shared.scheduleTest(context: context, inSeconds: 60)
                    testScheduled = true
                }
            } label: {
                InfoRow(title: "Test reminder", detail: testScheduled ? "Set for 1 minute from now" : "Rings 1 minute after you tap") {
                    pill(testScheduled ? "Again" : "Send")
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var unlimitedCard: some View {
        InfoCard(title: "MEDI Unlimited") {
            note("Your first \(Subscription.freeMedicationLimit) medicines are free, always, with every feature. MEDI Unlimited is a monthly subscription for adding more. Medicines you've added keep their alarms either way.")
            if subscription.isUnlimited {
                InfoRow(title: "MEDI Unlimited is on", first: true, compactTrailing: true) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Medi.addedTick)
                        .accessibilityHidden(true)
                }
                Button { showManageSubscription = true } label: {
                    InfoRow(title: "Manage subscription", chevron: true)
                }
                .buttonStyle(.plain)
            } else {
                // More than 3 is possible after a subscription ends, so never show "5 of 3".
                InfoRow(title: "Free medicines used", first: true) {
                    Text("\(min(meds.count, Subscription.freeMedicationLimit)) of \(Subscription.freeMedicationLimit)")
                        .font(.karla(21, .bold))
                        .foregroundStyle(Medi.ink)
                }
                MediButton(title: "Get MEDI Unlimited", style: .go, width: 280, fontSize: 24) { showPaywall = true }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            Button {
                Task {
                    restoreMessage = await subscription.restore()
                        ? "MEDI Unlimited is on."
                        : "No MEDI Unlimited subscription was found for this Apple Account."
                }
            } label: {
                InfoRow(title: "Restore purchases", chevron: true)
            }
            .buttonStyle(.plain)
        }
    }

    private var privacyCard: some View {
        InfoCard(title: "Privacy") {
            // The explanation runs the full width under the switch, so it isn't squeezed into a narrow column.
            let hideNote = "Reminders on the Lock Screen and Apple Watch say \"Morning meds\" instead of naming each medicine. Alarms never name them."
            VStack(alignment: .leading, spacing: 6) {
                Toggle(isOn: $hideMedicationNames) {
                    Text("Hide medicine names")
                        .font(.karla(21, .semibold))
                        .foregroundStyle(Medi.ink)
                }
                .tint(Medi.selected)
                .accessibilityHint(hideNote)
                Text(hideNote)
                    .font(.karla(17))
                    .foregroundStyle(Medi.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityHidden(true)
            }
            .infoRowSpacing(first: true)
            AppLockRow()
                .infoRowSpacing(first: false)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Medi.inkSecondary)
                    .accessibilityHidden(true)
                Text("Labels are read on this iPhone. Photos and health details are never uploaded.")
                    .font(.karla(17))
                    .foregroundStyle(Medi.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .infoRowSpacing(first: false)
            Button { confirmWipe = true } label: {
                InfoRow(title: "Delete all data", detail: "Medicines, history and profile", titleColor: Medi.danger)
            }
            .buttonStyle(.plain)
        }
    }

    private var aboutCard: some View {
        InfoCard(title: "About MEDI") {
            note(Medi.disclaimer)
            link("Privacy policy", to: Subscription.privacyPolicyURL, first: true)
            link("Help and support", to: Subscription.supportURL)
            link("Terms of use", to: Subscription.termsOfUseURL)
            InfoRow(title: "Version") {
                Text(Self.version)
                    .font(.karla(19))
                    .foregroundStyle(Medi.inkSecondary)
            }
        }
    }

    #if DEBUG
    /// Developer tools for demos and screenshots. Left out of the App Store build.
    private var demoCard: some View {
        InfoCard(title: "Demo") {
            Button {
                DemoData.seed(into: context)
                router.tab = .today
            } label: {
                InfoRow(title: "Load demo medications", first: true, chevron: true)
            }
            .buttonStyle(.plain)
        }
    }
    #endif

    // MARK: Pieces

    /// A grey explanation under a card's title.
    private func note(_ text: String) -> some View {
        Text(text)
            .font(.karla(17))
            .foregroundStyle(Medi.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 6)
            .padding(.bottom, 4)
    }

    /// A yellow pill on the right of a row, like Profile's Message button.
    private func pill(_ title: String) -> some View {
        Text(title)
            .font(.karla(17, .bold))
            .foregroundStyle(Medi.ink)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Medi.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    /// A row that opens a web page in Safari.
    private func link(_ title: String, to url: URL, first: Bool = false) -> some View {
        Link(destination: url) {
            InfoRow(title: title, first: first, compactTrailing: true) {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(Medi.inkSecondary)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens in Safari")
    }

    /// "1.0 (1)", from the app's Info.plist.
    private static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    private func status(_ on: Bool) -> some View {
        Image(systemName: on ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.system(size: 28))
            .foregroundStyle(on ? Medi.addedTick : Medi.danger)
            .accessibilityLabel(on ? "On" : "Off")
    }

    private func binding(for part: DayPart) -> Binding<Date> {
        Binding(
            get: { times[part] ?? ClockText.date(Date(), minutes: DayPartTimes.minutes(for: part)) },
            set: { newValue in
                times[part] = newValue
                DayPartTimes.set(ClockText.minutes(of: newValue), for: part)
            }
        )
    }

    private func refresh() async {
        alarmState = AlarmManager.shared.authorizationState
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsOn = settings.authorizationStatus == .authorized
    }
}

/// The switch for the MEDI lock, under Privacy.
private struct AppLockRow: View {
    @State private var message: String?
    private let lock = AppLock.shared
    private let method = AppLock.methodName

    var body: some View {
        let note = "Asks for \(method) each time you open MEDI. Alarms still ring, and Taken on the Lock Screen still works."
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding(get: { lock.isEnabled },
                                 set: { on in Task { message = await lock.setEnabled(on) } })) {
                Text("Lock with \(method)")
                    .font(.karla(21, .semibold))
                    .foregroundStyle(Medi.ink)
            }
            .tint(Medi.selected)
            .disabled(lock.isAuthenticating)
            .accessibilityHint(note)
            Text(note)
                .font(.karla(17))
                .foregroundStyle(Medi.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityHidden(true)
        }
        .alert("MEDI lock", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }
}

/// Picks one reminder time on a large wheel.
private struct ReminderTimeSheet: View {
    let part: DayPart
    @Binding var time: Date
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: part.symbol)
                    .foregroundStyle(part.color)
                    .accessibilityHidden(true)
                Text("\(part.title) reminder")
                    .foregroundStyle(Medi.ink)
            }
            .font(.karla(26, .bold))
            .accessibilityAddTraits(.isHeader)
            DatePicker("\(part.title) reminder time", selection: $time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
            MediButton(title: "Done", style: .go, width: 266, fontSize: 28) { dismiss() }
        }
        .padding(.top, 28)
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .presentationDetents([.height(400)])
        .presentationBackground(Medi.backgroundTop)
    }
}
