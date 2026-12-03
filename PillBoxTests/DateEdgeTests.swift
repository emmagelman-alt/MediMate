import Foundation
import XCTest
@testable import PillBox

/// Time zone changes, leap days and month ends. Each test sets the device's time zone and puts it back.
final class DateEdgeTests: XCTestCase {
    private var savedTimeZone: TimeZone!

    override func setUp() {
        super.setUp()
        savedTimeZone = NSTimeZone.default
    }

    override func tearDown() {
        NSTimeZone.default = savedTimeZone
        super.tearDown()
    }

    private func use(_ identifier: String) {
        NSTimeZone.default = TimeZone(identifier: identifier)!
    }

    /// The local calendar's date at noon, in whatever time zone is set now.
    private func localDay(_ year: Int, _ month: Int, _ day: Int) -> Date {
        let noon = Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
        return Calendar.current.startOfDay(for: noon)
    }

    /// A dose's key names the local date. After flying east, a key made for "today" must still say today,
    /// or "I took it" would be saved against yesterday's dose.
    func testSlotKeyNamesTheLocalDateAfterTheTimeZoneChanges() {
        use("America/New_York")
        _ = Scheduler.key(day: localDay(2026, 3, 10), minutes: 8 * 60)

        use("Asia/Tokyo")
        let day = localDay(2026, 3, 10)
        XCTAssertEqual(Scheduler.key(day: day, minutes: 8 * 60), "2026-03-10@0800")

        use("Pacific/Honolulu")
        XCTAssertEqual(Scheduler.key(day: localDay(2026, 3, 10), minutes: 21 * 60 + 30), "2026-03-10@2130")
    }

    func testSlotKeyRoundTripsToTheSameLocalDayInAnotherTimeZone() throws {
        use("America/Los_Angeles")
        _ = Scheduler.key(day: localDay(2026, 7, 4), minutes: 13 * 60)

        use("Europe/Paris")
        let day = localDay(2026, 7, 4)
        let (parsedDay, minutes) = try XCTUnwrap(Scheduler.parse(key: Scheduler.key(day: day, minutes: 13 * 60)))
        XCTAssertEqual(parsedDay, day)
        XCTAssertEqual(minutes, 13 * 60)
    }

    /// Reminder times are clock times: 8:00 AM means 8:00 AM wherever the phone is.
    func testDoseTimeIsTheLocalClockTimeInTheNewTimeZone() {
        use("Asia/Tokyo")
        let slot = DoseSlot(day: localDay(2026, 3, 10), minutes: 8 * 60, meds: [])
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: slot.date)
        XCTAssertEqual([parts.year, parts.month, parts.day, parts.hour, parts.minute], [2026, 3, 10, 8, 0])
    }

    func testLeapDayHasItsOwnDoses() throws {
        use("America/Chicago")
        let leapDay = localDay(2028, 2, 29)
        let medication = Medication(name: "Metformin", strength: "500 mg")
        let slots = Scheduler.slots(on: leapDay, meds: [medication])

        XCTAssertFalse(slots.isEmpty)
        XCTAssertTrue(slots.allSatisfy { $0.key.hasPrefix("2028-02-29@") })
        let (parsed, _) = try XCTUnwrap(Scheduler.parse(key: try XCTUnwrap(slots.first).key))
        XCTAssertEqual(parsed, leapDay)
    }

    func testTheDayAfterAMonthEndIsTheFirst() {
        use("America/Chicago")
        for (year, month, last) in [(2026, 1, 31), (2027, 2, 28), (2028, 2, 29), (2026, 4, 30), (2026, 12, 31)] {
            let next = Calendar.current.date(byAdding: .day, value: 1, to: localDay(year, month, last))!
            let key = Scheduler.key(day: next, minutes: 8 * 60)
            let expected = month == 12
                ? String(format: "%04d-01-01@0800", year + 1)
                : String(format: "%04d-%02d-01@0800", year, month + 1)
            XCTAssertEqual(key, expected, "after \(year)-\(month)-\(last)")
        }
    }
}
