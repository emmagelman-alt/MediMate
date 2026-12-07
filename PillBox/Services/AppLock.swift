import LocalAuthentication
import SwiftUI
import UIKit

/// The optional MEDI lock (Settings > Privacy). When it's on, Face ID, Touch ID or the iPhone passcode is
/// needed to see MEDI each time it opens. Alarms, backup reminders and the alarm's Taken button work as
/// usual, since none of them show MEDI's screens.
@MainActor
@Observable
final class AppLock {
    static let shared = AppLock()
    static let enabledKey = "appLockEnabled"

    private(set) var isEnabled: Bool
    private(set) var isLocked: Bool {
        didSet { if showsCover { AppLockCover.update(locked: isLocked) } }
    }
    private(set) var isAuthenticating = false
    /// Face ID is asked for once by itself each time MEDI is locked. After a cancel, the person taps Unlock,
    /// so a cancelled prompt doesn't keep coming back.
    private var promptPending: Bool

    private let defaults: UserDefaults
    private let canAuthenticate: () -> Bool
    private let authenticate: (String) async -> Bool
    private let showsCover: Bool

    init(defaults: UserDefaults = .standard,
         canAuthenticate: @escaping () -> Bool = AppLock.deviceHasPasscode,
         authenticate: @escaping (String) async -> Bool = AppLock.askDeviceOwner,
         showsCover: Bool = true) {
        self.defaults = defaults
        self.canAuthenticate = canAuthenticate
        self.authenticate = authenticate
        self.showsCover = showsCover
        let on = defaults.bool(forKey: Self.enabledKey)
        isEnabled = on
        isLocked = on
        promptPending = on
    }

    /// MEDI went to the background: lock it, so it's covered in the app switcher and asks again next time.
    func appWentToBackground() {
        guard isEnabled else { return }
        isLocked = true
        promptPending = true
    }

    /// MEDI is on screen: put the cover up if it's locked, and ask for Face ID once.
    func appBecameActive() async {
        if showsCover { AppLockCover.update(locked: isLocked) }
        guard isLocked, promptPending else { return }
        promptPending = false
        await unlock()
    }

    /// Asks for Face ID, Touch ID or the passcode. Returns whether MEDI is unlocked.
    @discardableResult
    func unlock() async -> Bool {
        guard isLocked else { return true }
        guard !isAuthenticating else { return false }
        isAuthenticating = true
        defer { isAuthenticating = false }
        if await authenticate("Unlock MEDI to see your medicines.") { isLocked = false }
        return !isLocked
    }

    /// Turns the lock on or off. Turning it on needs one successful check first, so nobody turns on a lock
    /// they can't open. Returns a message for the person when it can't be turned on.
    func setEnabled(_ on: Bool) async -> String? {
        if on {
            guard canAuthenticate() else {
                return "Set a passcode for this iPhone in the Settings app first. The MEDI lock uses it."
            }
            guard await authenticate("Turn on the MEDI lock.") else { return nil }
        }
        isEnabled = on
        defaults.set(on, forKey: Self.enabledKey)
        if !on { isLocked = false }
        return nil
    }

    /// "Face ID", "Touch ID", "Optic ID" or "Passcode", for button and setting names.
    static var methodName: String {
        let context = LAContext()
        _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
        switch context.biometryType {
        case .faceID: return "Face ID"
        case .touchID: return "Touch ID"
        case .opticID: return "Optic ID"
        default: return "Passcode"
        }
    }

    /// The lock needs an iPhone passcode (Face ID and Touch ID fall back to it).
    nonisolated static func deviceHasPasscode() -> Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    nonisolated static func askDeviceOwner(reason: String) async -> Bool {
        let context = LAContext()
        return (try? await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}

/// Covers all of MEDI while it's locked, including screens shown on top such as "Take your meds", which a
/// cover inside the main window would leave showing. Lives in its own window above the app's.
@MainActor
enum AppLockCover {
    private static var window: UIWindow?

    static func update(locked: Bool) {
        if locked {
            guard window == nil,
                  let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
            else { return }
            let cover = UIWindow(windowScene: scene)
            cover.windowLevel = .alert + 1
            cover.rootViewController = UIHostingController(rootView: LockedView())
            cover.makeKeyAndVisible()
            window = cover
        } else if let cover = window {
            cover.isHidden = true
            window = nil
            cover.windowScene?.windows.first { $0 !== cover && !$0.isHidden }?.makeKey()
        }
    }
}

/// What MEDI shows while it's locked.
struct LockedView: View {
    private let lock = AppLock.shared

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 56))
                .foregroundStyle(Medi.ink)
                .accessibilityHidden(true)
            Text("MEDI is locked")
                .font(.karla(34, .bold))
                .foregroundStyle(Medi.ink)
                .accessibilityAddTraits(.isHeader)
            Text("Alarms still ring, and you can still press Taken on the Lock Screen.")
                .font(.karla(20))
                .foregroundStyle(Medi.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            MediButton(title: "Unlock with \(AppLock.methodName)", style: .go, width: 300, fontSize: 24) {
                Task { await lock.unlock() }
            }
            .disabled(lock.isAuthenticating)
            .padding(.top, 10)
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(MediBackground())
        .preferredColorScheme(.light)
        .mediTextSizeLimit()
    }
}
