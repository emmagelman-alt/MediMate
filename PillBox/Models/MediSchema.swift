import SwiftData

/// The first released shape of MEDI's saved data. Every App Store version records which schema version its
/// store was written with, so a later update that changes a model can move people's medicines across
/// instead of failing to open them.
///
/// To change a model after release: copy today's model classes into this enum (so V1 keeps describing the
/// old shape), add `MediSchemaV2` with the new classes and a higher version, then list V2 and a
/// `MigrationStage` in `MediMigrationPlan`.
enum MediSchemaV1: VersionedSchema {
    static var versionIdentifier: Schema.Version { Schema.Version(1, 0, 0) }

    static var models: [any PersistentModel.Type] {
        [Medication.self, Bottle.self, Prescriber.self, DoseLog.self]
    }
}

/// How saved data moves from one schema version to the next. Only one version exists so far.
enum MediMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [MediSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}
