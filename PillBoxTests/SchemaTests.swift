import Foundation
import SwiftData
import XCTest
@testable import PillBox

final class SchemaTests: XCTestCase {
    /// Builds made before the schema was versioned saved medicines without a version. The versioned
    /// schema must still open that store and keep everything in it.
    @MainActor
    func testUnversionedStoreOpensWithTheVersionedSchema() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("default.store")

        do {
            let old = Schema([Medication.self, Bottle.self, Prescriber.self, DoseLog.self])
            let container = try ModelContainer(for: old, configurations: ModelConfiguration(schema: old, url: url))
            container.mainContext.insert(Medication(name: "Metformin", strength: "500 mg"))
            try container.mainContext.save()
        }

        let schema = Schema(versionedSchema: MediSchemaV1.self)
        let container = try ModelContainer(for: schema, migrationPlan: MediMigrationPlan.self,
                                           configurations: ModelConfiguration(schema: schema, url: url))
        let meds = try container.mainContext.fetch(FetchDescriptor<Medication>())
        XCTAssertEqual(meds.map(\.name), ["Metformin"])
    }

    func testVersionOneListsEveryModel() {
        let names = Set(MediSchemaV1.models.map { String(describing: $0) })
        XCTAssertEqual(names, ["Medication", "Bottle", "Prescriber", "DoseLog"])
    }
}
