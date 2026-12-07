import SwiftData
import SwiftUI

@main
struct PillBoxApp: App {
    @State private var router = AppRouter.shared

    init() {
        ReminderService.shared.configure()
        Subscription.shared.start()
        DataProtection.startWatching()
        #if DEBUG
        // Fills the app with the made-up demo patient, for screenshots. Not in the App Store build.
        if ProcessInfo.processInfo.arguments.contains("-seedDemoData") {
            DemoData.seed(into: AppModel.container.mainContext)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(router)
                .tint(Color("AccentColor"))
                // The MEDI redesign is light only.
                .preferredColorScheme(.light)
                .mediTextSizeLimit()
                // Set on the screen rather than the scene, so the saved medicines are only opened once there's
                // something to show. The alarm's Taken button can start MEDI in the background on a locked
                // iPhone, when they can't be opened.
                .modelContainer(AppModel.container)
        }
    }
}
