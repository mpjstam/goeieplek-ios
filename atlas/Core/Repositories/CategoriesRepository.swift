import Foundation
import SwiftData

enum CategoryError: LocalizedError {
  case cannotDeleteLastCategory
  case duplicateName

  var errorDescription: String? {
    switch self {
    case .cannotDeleteLastCategory:
      return String(localized: "Je hebt minstens één categorie nodig.")
    case .duplicateName:
      return String(localized: "Er bestaat al een categorie met die naam.")
    }
  }
}

class CategoriesRepository {
  private let modelContext: ModelContext

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func fetchCategories() throws -> [Category] {
    var descriptor = FetchDescriptor<Category>()
    descriptor.sortBy = [SortDescriptor(\.sortOrder)]
    return try modelContext.fetch(descriptor)
  }

  func seedDefaultsIfNeeded() throws {
    let existing = try fetchCategories()
    guard !existing.isEmpty else {
      let defaults = ["restaurant", "hotel", "uitzicht", "activiteit", "parkeren", "overig"]
      for (index, name) in defaults.enumerated() {
        modelContext.insert(Category(name: name, sortOrder: index))
      }
      try modelContext.save()
      return
    }
    try migrateLegacyEnglishNames(in: existing)
  }

  /// One-time rename for installs seeded before the app's UI went fully Dutch —
  /// without this, an upgrading tester keeps English category names forever,
  /// since `seedDefaultsIfNeeded()` only runs against an empty table.
  private static let legacyEnglishNames = [
    "viewpoint": "uitzicht",
    "activity": "activiteit",
    "parking": "parkeren",
    "other": "overig",
  ]

  /// Merges categories that share a name (case-insensitively), keeping the one
  /// with the lowest `sortOrder` and deleting the rest.
  ///
  /// `seedDefaultsIfNeeded()` runs synchronously at launch, before CloudKit's
  /// async initial import has a chance to complete — so a fresh install can see
  /// an empty local table, seed six defaults with fresh random `id`s, and then
  /// have CloudKit merge in another six of the same names moments later (each
  /// its own record, since `@Attribute(.unique)` isn't supported under
  /// CloudKit). Safe to call anytime: `Place.category` matches by name string,
  /// not a relationship to a specific `Category` row, so no place is affected
  /// by which duplicate survives.
  func deduplicateByNameIfNeeded() throws {
    let categories = try fetchCategories()
    let groups = Dictionary(grouping: categories) { $0.name.lowercased() }
    var didChange = false
    for group in groups.values where group.count > 1 {
      for duplicate in group.sorted(by: { $0.sortOrder < $1.sortOrder }).dropFirst() {
        modelContext.delete(duplicate)
        didChange = true
      }
    }
    if didChange {
      try modelContext.save()
    }
  }

  private func migrateLegacyEnglishNames(in categories: [Category]) throws {
    var didChange = false
    for category in categories {
      guard let newName = Self.legacyEnglishNames[category.name.lowercased()] else { continue }
      let oldName = category.name
      category.name = newName
      let affectedPlaces = try modelContext.fetch(
        FetchDescriptor<Place>(predicate: #Predicate { $0.category == oldName })
      )
      for place in affectedPlaces {
        place.category = newName
      }
      didChange = true
    }
    if didChange {
      try modelContext.save()
    }
  }

  @discardableResult
  func addCategory(name: String) throws -> Category {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let existing = try fetchCategories()
    guard !existing.contains(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
      throw CategoryError.duplicateName
    }
    let maxOrder = existing.map(\.sortOrder).max() ?? -1
    let category = Category(name: trimmed, sortOrder: maxOrder + 1)
    modelContext.insert(category)
    try modelContext.save()
    return category
  }

  func renameCategory(_ category: Category, to newName: String) throws {
    let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
    let existing = try fetchCategories()
    guard !existing.contains(where: { $0.id != category.id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) else {
      throw CategoryError.duplicateName
    }

    let oldName = category.name
    category.name = trimmed

    let affectedPlaces = try modelContext.fetch(
      FetchDescriptor<Place>(predicate: #Predicate { $0.category == oldName })
    )
    for place in affectedPlaces {
      place.category = trimmed
    }
    try modelContext.save()
  }

  func deleteCategory(_ category: Category) throws {
    let remaining = try fetchCategories().filter { $0.id != category.id }
    guard let fallback = remaining.first else {
      throw CategoryError.cannotDeleteLastCategory
    }

    let name = category.name
    let fallbackName = fallback.name
    let affectedPlaces = try modelContext.fetch(
      FetchDescriptor<Place>(predicate: #Predicate { $0.category == name })
    )
    for place in affectedPlaces {
      place.category = fallbackName
    }

    modelContext.delete(category)
    try modelContext.save()
  }
}
