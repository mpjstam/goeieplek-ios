import SwiftUI
import SwiftData
import CoreData

@main
struct AtlasApp: App {
  let modelContainer: ModelContainer

  var body: some Scene {
    WindowGroup {
      RootView()
        .modelContainer(modelContainer)
    }
  }

  init() {
    AtlasFont.register()
    AtlasAppearance.apply()

    let schema = Schema([Collection.self, Place.self, Photo.self, Category.self])
    // Step B of the CloudKit rollout (see memory/plan history): both prerequisites
    // are now shipped — every SwiftData attribute has a declared default, and
    // Collection.places / Place.photos are Optional relationships (Models.swift).
    // Private-database sync so a user's data survives reinstall and syncs across
    // their own devices under iCloud.studiostam.atlas.
    let config = ModelConfiguration(
      "Atlas",
      schema: schema,
      cloudKitDatabase: .private("iCloud.studiostam.atlas")
    )
    do {
      modelContainer = try ModelContainer(for: schema, configurations: config)
    } catch {
      fatalError("Failed to initialize ModelContainer: \(error)")
    }

    let categoriesRepository = CategoriesRepository(modelContext: modelContainer.mainContext)
    try? categoriesRepository.seedDefaultsIfNeeded()
    try? categoriesRepository.deduplicateByNameIfNeeded()

    let collectionsRepository = CollectionsRepository(modelContext: modelContainer.mainContext)
    try? collectionsRepository.backfillSortOrderIfNeeded()

    // CloudKit's initial import happens asynchronously and can land well after
    // the seeding/dedup pass above already ran, so a fresh install can still
    // pick up duplicate defaults moments after launch. Re-running the cheap
    // dedup pass on every remote-change notification self-heals that within
    // the same session instead of requiring a relaunch.
    NotificationCenter.default.addObserver(
      forName: .NSPersistentStoreRemoteChange,
      object: nil,
      queue: .main
    ) { [modelContainer] _ in
      // The closure itself is `@Sendable` regardless of `queue: .main`, so the
      // compiler can't statically treat it as main-actor-isolated — hop
      // explicitly to reach `mainContext`, which the runtime queue already
      // guarantees is safe.
      Task { @MainActor in
        let repository = CategoriesRepository(modelContext: modelContainer.mainContext)
        try? repository.deduplicateByNameIfNeeded()
      }
    }
  }
}
