import Foundation
import SwiftData
import XCTest
@testable import PillBox

enum TestSupport {
    /// A wall-clock date in the device's own time zone. The app works out days, parts of the day and
    /// expiry in `Calendar.current`, so test dates must use the same zone. A fixed zone would put
    /// "midnight on the 23rd" on the 22nd on a device set to a time zone west of it.
    static func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    /// The Gregorian calendar in the device's own time zone, matching `date(_:_:_:)`.
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    @MainActor
    static func inMemoryContainer() throws -> ModelContainer {
        // The same versioned schema and migration plan the app opens its store with.
        let schema = Schema(versionedSchema: MediSchemaV1.self)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try ModelContainer(for: schema, migrationPlan: MediMigrationPlan.self, configurations: configuration)
    }
}

extension XCTestCase {
    /// Documents a review finding as an executable regression test while keeping the suite usable
    /// before the production fix lands. XCTest reports an unexpected pass once the defect is fixed.
    func knownIssue(_ reviewFinding: Int, _ explanation: String) {
        XCTExpectFailure("Review finding \(reviewFinding): \(explanation)")
    }
}
