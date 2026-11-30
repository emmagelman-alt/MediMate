import XCTest
@testable import PillBox

final class LabelParserTests: XCTestCase {
    func testSampleLabelParsesCoreMedicationFields() throws {
        let sample = try XCTUnwrap(SampleLabel.all.first { $0.asset == "label-lisinopril" })
        let parsed = LabelParser.parse(lines: sample.fullText, today: TestSupport.date(2026, 11, 23))

        XCTAssertEqual(parsed.name, "Lisinopril")
        XCTAssertEqual(parsed.strength, "10 mg")
        XCTAssertEqual(parsed.pillsPerDose, 1)
        XCTAssertEqual(parsed.form, "tablet")
        XCTAssertEqual(parsed.timesPerDay, 1)
        XCTAssertEqual(parsed.dayParts, [.morning])
        XCTAssertEqual(parsed.quantity, 30)
        XCTAssertEqual(parsed.refills, 2)
        XCTAssertEqual(parsed.prescriberName, "Dr. Sarah Chen")
        XCTAssertEqual(parsed.patientName, "Jordan Rivera")
        XCTAssertEqual(parsed.pillShape, "round")
        XCTAssertTrue(parsed.pillScored)
    }

    func testEveryHoursDirectionsSetIntervalAndMinimumGap() {
        let parsed = LabelParser.parse(lines: [
            "AMOXICILLIN 500 MG CAPSULE",
            "TAKE 1 CAPSULE BY MOUTH EVERY 8 HOURS",
            "EXP: 12/03/2027"
        ], today: TestSupport.date(2026, 11, 23))

        XCTAssertEqual(parsed.frequency, .everyHours)
        XCTAssertEqual(parsed.intervalHours, 8)
        XCTAssertEqual(parsed.minHoursApart, 8)
        XCTAssertEqual(parsed.timesPerDay, 3)
    }

    func testWeeklyDirectionsWithExplicitWeekdayPreserveThatWeekday() {
        let parsed = LabelParser.parse(lines: [
            "METHOTREXATE 10 MG TABLET",
            "TAKE ONE TABLET BY MOUTH ONCE WEEKLY ON MONDAY",
            "EXP: 12/03/2027"
        ], today: TestSupport.date(2026, 11, 23))

        XCTAssertEqual(parsed.weekdays, [2], "Calendar weekday 2 is Monday")
    }

    func testWeeklyDirectionsWithoutWeekdayDoNotInventTheScanDay() {
        let parsed = LabelParser.parse(lines: [
            "METHOTREXATE 10 MG TABLET",
            "TAKE ONE TABLET BY MOUTH ONCE WEEKLY",
            "EXP: 12/03/2027"
        ], today: TestSupport.date(2026, 11, 23))

        XCTAssertTrue(parsed.weekdays.isEmpty, "An unspecified weekday must remain unresolved for user confirmation")
    }

    func testInvalidCalendarExpirationDateIsRejected() {
        let parsed = LabelParser.parse(lines: [
            "LISINOPRIL 10 MG TABLET",
            "TAKE ONE TABLET BY MOUTH DAILY",
            "EXP: 02/31/2027"
        ], today: TestSupport.date(2026, 11, 23))

        XCTAssertNil(parsed.expiration)
        XCTAssertFalse(parsed.found.contains("expiration"))
    }

    func testMonthOnlyExpirationUsesLastDayOfMonth() throws {
        let parsed = LabelParser.parse(lines: [
            "METFORMIN 500 MG TABLET",
            "TAKE ONE TABLET BY MOUTH DAILY",
            "EXP: 02/2028"
        ], today: TestSupport.date(2026, 11, 23))
        let date = try XCTUnwrap(parsed.expiration)
        let components = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)

        XCTAssertEqual(components.year, 2028)
        XCTAssertEqual(components.month, 2)
        XCTAssertEqual(components.day, 29)
    }

    func testWeeklyLabelWithoutWeekdayWaitsForTheDayInsteadOfBecomingDaily() {
        let parsed = LabelParser.parse(lines: [
            "METHOTREXATE 10 MG TABLET",
            "TAKE ONE TABLET BY MOUTH ONCE WEEKLY",
            "EXP: 12/03/2027"
        ], today: TestSupport.date(2026, 11, 23))
        var draft = MedDraft(parsed: parsed)

        XCTAssertTrue(parsed.weeklyDayMissing)
        XCTAssertFalse(draft.everyDay, "A weekly medicine must never be saved as every day")
        XCTAssertTrue(draft.needsWeekday)
        draft.weekdays = [2]
        XCTAssertFalse(draft.needsWeekday)
    }

    func testRealCalendarDatesStillParse() throws {
        let parsed = LabelParser.parse(lines: [
            "LISINOPRIL 10 MG TABLET",
            "TAKE ONE TABLET BY MOUTH DAILY",
            "EXP: 02/29/2028"
        ], today: TestSupport.date(2026, 11, 23))
        let expiration = try XCTUnwrap(parsed.expiration)
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: expiration)

        XCTAssertEqual([parts.year, parts.month, parts.day], [2028, 2, 29])
    }
}
