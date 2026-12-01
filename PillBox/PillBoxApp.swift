import SwiftData
import SwiftUI

@main
struct PillBoxApp: App {
    @State private var router = AppRouter.shared

    init() {
        ReminderService.shared.configure()
        Subscription.shared.start()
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
        }
        .modelContainer(AppModel.container)
    }
}
