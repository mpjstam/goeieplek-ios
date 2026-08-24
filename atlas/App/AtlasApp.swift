import SwiftUI
import SwiftData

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

    let collectionsRepository = CollectionsRepository(modelContext: modelContainer.mainContext)
    try? collectionsRepository.backfillSortOrderIfNeeded()
  }
}
