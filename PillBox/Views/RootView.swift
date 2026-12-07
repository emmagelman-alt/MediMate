import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppRouter.self) private var router
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var meds: [Medication]
    @Query private var logs: [DoseLog]
    /// The MEDI welcome screen shows when the app opens with no medications (or with `-screen welcome`).
    @State private var welcomePending = AppModel.launchScreen == nil || AppModel.launchScreen == "welcome"

    /// Home before any medication has been added.
    private var onboarding: Bool { meds.isEmpty && router.tab == .today }

    private var showWelcome: Bool {
        welcomePending && (meds.isEmpty || AppModel.launchScreen == "welcome")
    }

    var body: some View {
        if AppModel.storeError != nil {
            StoreErrorView()
        } else {
            mainScreens
        }
    }

    private var mainScreens: some View {
        @Bindable var router = router
        return Group {
            if showWelcome {
                WelcomeView {
                    withAnimation(.easeInOut(duration: 0.35)) { welcomePending = false }
                    Task { await ReminderService.shared.requestPermissions() }
                }
                .transition(.opacity)
            } else {
                Group {
                    switch router.tab {
                    case .today: TodayView()
                    case .add: AddMedView()
                    case .pillBox: MediPillBoxView()
                    case .meds: InfoView()
                    case .settings: SettingsView()
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    MediTabBar(tab: $router.tab, highlightAdd: onboarding)
                }
                // During onboarding the sun on Home holds an arrow pointing at the + tab.
                .overlayPreferenceValue(AddTabBoundsKey.self) { plus in
                    if onboarding, let plus { SunPointer(target: plus) }
                }
                .transition(.opacity)
            }
        }
        .fullScreenCover(item: activeSlot) { slot in
            TakeMedsView(slot: slot)
                .mediTextSizeLimit()
        }
        .sheet(isPresented: $router.showAlerts) { AlertsView().mediTextSizeLimit() }
        .reportsSaveErrors()
        .task {
            SavedDataFixes.run(context: context)
            // On first launch, ask for alarm and notification permission after START, not over the welcome screen.
            if !showWelcome { await ReminderService.shared.requestPermissions() }
            await ReminderService.shared.rescheduleAll(context: context)
            ScreenRoutes.apply(AppModel.launchScreen, context: context)
            checkForDueDose()
        }
        // A dose alarm that starts ringing while MEDI is open covers the screen straight away.
        .task { await ReminderService.shared.watchRingingAlarms() }
        .onReceive(Timer.publish(every: 20, on: .main, in: .common).autoconnect()) { _ in checkForDueDose() }
        .task { await AppLock.shared.appBecameActive() }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                // Doses confirmed on the Lock Screen are recorded before checking what's due.
                DoseActions.applyPendingDoses(context: context)
                checkForDueDose()
                Task { await ReminderService.shared.rescheduleAll(context: context) }
                Task { await AppLock.shared.appBecameActive() }
            case .background:
                AppLock.shared.appWentToBackground()
                // Label photos added since MEDI opened get the same protection before the iPhone locks.
                DataProtection.protectStoredFiles()
            default:
                break
            }
        }
        // "Scan a new label" buttons elsewhere in the app open the + tab.
        .onChange(of: router.showScanner) { _, open in
            guard open else { return }
            router.showScanner = false
            router.showAlerts = false
            welcomePending = false
            router.tab = .add
        }
        .onChange(of: meds.count) {
            Task { await ReminderService.shared.rescheduleAll(context: context) }
        }
    }

    private var activeSlot: Binding<DoseSlot?> {
        Binding(
            get: { router.activeSlotKey.flatMap { DoseActions.slot(for: $0, context: context) } },
            set: { router.activeSlotKey = $0?.key }
        )
    }

    /// If a dose is due while the app is open, cover the screen until it's confirmed or snoozed.
    private func checkForDueDose() {
        guard router.activeSlotKey == nil, AppModel.launchScreen == nil else { return }
        // Read the doses again rather than use `logs`, which updates a moment later: a dose confirmed on the
        // Lock Screen may have been recorded just now.
        let logs = (try? context.fetch(FetchDescriptor<DoseLog>())) ?? self.logs
        // An alarm that was stopped (perhaps on the Lock Screen, without opening the app) comes back first.
        // This also catches test reminders, which aren't at a regular dose time.
        if let key = AppRouter.awaitingSlotKey {
            if let slot = DoseActions.slot(for: key, context: context), Scheduler.status(of: slot, logs: logs) == .due {
                router.openTakeScreen(slotKey: key)
                return
            }
            UserDefaults.standard.removeObject(forKey: AppRouter.awaitingKey)
        }
        let due = Scheduler.slots(on: Date(), meds: meds).first {
            !router.closedForNow.contains($0.key) && Scheduler.status(of: $0, logs: logs) == .due
        }
        if let due { router.openTakeScreen(slotKey: due.key) }
    }
}

/// Shown instead of the app when the saved medicines can't be opened. Nothing is changed on disk and the
/// alarms already set keep ringing, so updating or restarting can still recover everything.
struct StoreErrorView: View {
    var body: some View {
        ContentUnavailableView {
            Label("MEDI can't open your medicines", systemImage: "exclamationmark.triangle.fill")
        } description: {
            Text("Your saved medicines are still on this iPhone, and alarms that were already set keep ringing. Restart your iPhone and open MEDI again. If this keeps happening, check the App Store for an update to MEDI.")
        }
    }
}
