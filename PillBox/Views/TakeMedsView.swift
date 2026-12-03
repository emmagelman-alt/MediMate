import SwiftData
import SwiftUI

/// Full-screen "Time for your meds" screen. It can only be closed by confirming or snoozing.
struct TakeMedsView: View {
    let slot: DoseSlot
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @State private var showSnooze = false
    @State private var confirmed = false

    /// Dark ink on the morning orange and afternoon blue, white on the evening purple and night blue.
    private var headerText: Color {
        switch slot.dayPart {
        case .morning, .afternoon: Medi.ink
        case .evening, .night: .white
        }
    }

    var body: some View {
        ZStack {
            // The colour stays solid behind the header so its text keeps 4.5:1 contrast, then fades out.
            LinearGradient(stops: [.init(color: slot.dayPart.color, location: 0),
                                   .init(color: slot.dayPart.color, location: 0.4),
                                   .init(color: slot.dayPart.color.opacity(0.65), location: 0.65),
                                   .init(color: Color(.systemBackground), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                VStack(spacing: 8) {
                    Image(systemName: slot.dayPart.symbol)
                        .font(.system(size: 44))
                        .foregroundStyle(headerText)
                        .frame(width: 88, height: 88)
                        .background(.white.opacity(0.22), in: Circle())
                        .symbolEffect(.pulse, options: .repeating, isActive: !confirmed)
                        .accessibilityHidden(true)
                    Text("Time for your").font(.title3.weight(.medium))
                    Text(slot.title).font(.system(size: 38, weight: .bold, design: .rounded))
                    Text("\(slot.timeText) · \(slot.date.formatted(.dateTime.weekday(.wide).month().day()))")
                        .font(.headline)
                        .opacity(0.9)
                }
                .foregroundStyle(headerText)
                .multilineTextAlignment(.center)
                // At large text sizes the header wraps instead of being cut off; the list of meds scrolls.
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 20)
                .padding(.top, 24)
                // VoiceOver reads "Time for your Evening meds, 6:00 PM, Monday, November 30" as one heading.
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(slot.meds) { med in
                            HStack(spacing: 14) {
                                PillIcon(colorIndex: med.colorIndex, form: med.form, size: 52)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(med.displayName).font(.title3.weight(.semibold))
                                    Text(med.doseText).font(.body).foregroundStyle(.secondary)
                                    if !med.instructions.isEmpty {
                                        Label(med.instructions, systemImage: "info.circle")
                                            .font(.subheadline).foregroundStyle(Medi.warningText)
                                    }
                                }
                                Spacer()
                            }
                            .padding(14)
                            // One VoiceOver stop per medicine: name, dose and instructions together.
                            .accessibilityElement(children: .combine)
                            .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                            .shadow(color: .black.opacity(0.08), radius: 8, y: 3)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 4)
                }

                VStack(spacing: 12) {
                    Button(action: confirm) {
                        Label(slot.meds.count == 1 ? "I took it" : "I took all \(slot.meds.count)", systemImage: "checkmark.circle.fill")
                            .font(.title3.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 60)
                    }
                    .buttonStyle(.borderedProminent)
                    // A deeper green than the system one, so the white label reads at 5.4:1 (system green is 2.2:1).
                    .tint(Medi.takenButton)
                    .buttonBorderShape(.roundedRectangle(radius: 20))

                    Button { showSnooze = true } label: {
                        Label(SnoozeStore.canSnooze(slot) ? "Snooze" : "Not now", systemImage: "zzz")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 48)
                    }
                    .buttonStyle(.bordered)
                    .tint(Medi.ink)
                    .buttonBorderShape(.roundedRectangle(radius: 18))

                    Text("This reminder stays until you confirm you took your meds.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
        }
        .interactiveDismissDisabled()
        .reportsSaveErrors()
        .sensoryFeedback(.success, trigger: confirmed)
        .sheet(isPresented: $showSnooze) { SnoozeSheet(slot: slot).mediTextSizeLimit() }
        .onAppear {
            if router.showSnoozeOnOpen { showSnooze = true; router.showSnoozeOnOpen = false }
        }
    }

    private func confirm() {
        guard DoseActions.markTaken(slotKey: slot.key, context: context) else { return }
        confirmed = true
        Task { await ReminderService.shared.rescheduleAll(context: context) }
    }
}

/// Snooze choices. The reminder can only move later within the same part of the day, on the same day.
struct SnoozeSheet: View {
    let slot: DoseSlot
    @Environment(\.modelContext) private var context
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @State private var custom = Date().addingTimeInterval(20 * 60)

    var body: some View {
        let now = Date()
        let options = SnoozeStore.options(for: slot, now: now)
        let earliest = options.base.addingTimeInterval(60)
        NavigationStack {
            List {
                if !options.presets.isEmpty {
                    Section(options.base > now ? "Remind me after \(slot.timeText)" : "Remind me again") {
                        ForEach(options.presets, id: \.self) { minutes in
                            let date = options.base.addingTimeInterval(Double(minutes) * 60)
                            Button { snooze(until: date) } label: {
                                HStack {
                                    Text(minutes == 60 ? "1 hour later" : "\(minutes) minutes later")
                                    Spacer()
                                    Text(date.formatted(date: .omitted, time: .shortened)).foregroundStyle(.secondary)
                                }
                                .font(.body.weight(.medium))
                            }
                        }
                    }
                }
                if options.latest > earliest {
                    Section {
                        DatePicker("Pick a time", selection: $custom, in: earliest...options.latest, displayedComponents: .hourAndMinute)
                        Button("Snooze until \(custom.formatted(date: .omitted, time: .shortened))") { snooze(until: custom) }
                            .font(.body.weight(.semibold))
                    }
                }
                if options.latest <= earliest {
                    // The part of the day is over. Snoozing would run into the next part's meds, but the
                    // person mustn't be stuck on this screen either, or they'd confirm a dose they didn't take.
                    Section {
                        Button("Close for now") { router.closeForNow(slotKey: slot.key) }
                            .font(.body.weight(.semibold))
                    } footer: {
                        Text("The \(slot.dayPart.title.lowercased()) is over, so these meds can't be snoozed into the next part of the day. Backup reminders keep coming for a little while. If you're not sure whether to take a late dose, ask your pharmacist.")
                    }
                }
                Section {
                    Label {
                        Text(options.latest > earliest
                             ? "\(slot.dayPart.title) meds can be snoozed until \(options.latest.formatted(date: .omitted, time: .shortened)) today at the latest. The reminder can't be turned off until you take them."
                             : "This dose stays on your pill box as not taken.")
                    } icon: {
                        Image(systemName: "lock.fill").foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Snooze reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Back") { dismiss() } } }
            .onAppear { custom = min(max(custom, earliest), options.latest) }
        }
        .presentationDetents([.medium, .large])
    }

    private func snooze(until date: Date) {
        DoseActions.snooze(slotKey: slot.key, until: date, context: context)
        dismiss()
    }
}
