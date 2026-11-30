import os
import SwiftData
import SwiftUI

extension ModelContext {
    /// Saves the changes. If that fails, the error is logged, the unsaved changes are undone so the screens
    /// match what's really stored, and `message` (when given) is shown to the person, instead of the change
    /// quietly disappearing the next time MEDI opens.
    @MainActor @discardableResult
    func saveOrReport(_ message: String?) -> Bool {
        do {
            try save()
            return true
        } catch {
            Logger(subsystem: "com.emmagelman.PillBox", category: "storage")
                .error("Save failed: \(error.localizedDescription, privacy: .public)")
            rollback()
            if let message { AppRouter.shared.saveError = message }
            return false
        }
    }
}

/// Shows the "Couldn't save" message. Attached to the main screen and to each full-screen page and sheet
/// that saves, because SwiftUI can only show an alert from the screen that's currently on top.
struct SaveErrorAlert: ViewModifier {
    private let router = AppRouter.shared

    func body(content: Content) -> some View {
        content.alert("Couldn't save", isPresented: Binding(
            get: { router.saveError != nil },
            set: { if !$0 { router.saveError = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(router.saveError ?? "")
        }
    }
}

extension View {
    func reportsSaveErrors() -> some View { modifier(SaveErrorAlert()) }
}
