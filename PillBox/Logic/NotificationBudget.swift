import Foundation
import UserNotifications

/// iOS keeps at most 64 pending notifications per app and silently drops the rest, so MEDI decides which
/// ones to keep instead of letting iOS pick. Alarms are separate and don't count toward this limit.
enum NotificationBudget {
    /// iOS's limit on pending notifications for one app.
    static let limit = 64
    /// Expiration warnings that always get a place, so a week of dose reminders can't crowd them all out.
    static let expiryReserve = 8

    enum Kind {
        /// The reminder at the dose time itself, used when alarms aren't allowed.
        case doseTime
        /// "Open MEDI to keep your reminders on", before the scheduled week runs out.
        case horizonNotice
        /// A backup reminder after the dose time, until the dose is confirmed.
        case followUp
        /// A warning before a bottle expires.
        case expiry
    }

    struct Candidate {
        var kind: Kind
        var fire: Date
        var request: UNNotificationRequest
    }

    /// Picks at most `available` notifications, in this order:
    /// 1. the notice that the schedule is running out
    /// 2. reminders at dose times, soonest first (only made when alarms are off)
    /// 3. the soonest `expiryReserve` expiration warnings
    /// 4. backup reminders, soonest first
    /// 5. any other expiration warnings, soonest first
    /// The result is sorted by when each one fires.
    static func choose(_ candidates: [Candidate], available: Int) -> [Candidate] {
        var room = max(0, min(available, limit))
        var chosen: [Candidate] = []
        func take(_ items: some Sequence<Candidate>) {
            for item in items where room > 0 {
                chosen.append(item)
                room -= 1
            }
        }
        let soonestFirst = candidates.sorted { $0.fire < $1.fire }
        let expiry = soonestFirst.filter { $0.kind == .expiry }
        take(soonestFirst.filter { $0.kind == .horizonNotice })
        take(soonestFirst.filter { $0.kind == .doseTime })
        take(expiry.prefix(expiryReserve))
        take(soonestFirst.filter { $0.kind == .followUp })
        take(expiry.dropFirst(expiryReserve))
        return chosen.sorted { $0.fire < $1.fire }
    }
}
