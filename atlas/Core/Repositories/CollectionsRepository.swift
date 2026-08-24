import Foundation
import SwiftData

class CollectionsRepository {
  private let modelContext: ModelContext

  init(modelContext: ModelContext) {
    self.modelContext = modelContext
  }

  func fetchCollections() throws -> [Collection] {
    var descriptor = FetchDescriptor<Collection>()
    descriptor.sortBy = [SortDescriptor(\.sortOrder)]
    return try modelContext.fetch(descriptor)
  }

  func createCollection(name: String, notes: String = "") throws -> Collection {
    let maxOrder = try fetchCollections().map(\.sortOrder).max() ?? -1
    let collection = Collection(name: name, notes: notes, sortOrder: maxOrder + 1)
    modelContext.insert(collection)
    try modelContext.save()
    return collection
  }

  /// Persists a new manual order — `collections` is the full list, already
  /// reordered by the caller (`Array.move(fromOffsets:toOffset:)`, the same
  /// helper `List.onMove` is built around).
  func reorderCollections(_ collections: [Collection]) throws {
    for (index, collection) in collections.enumerated() {
      collection.sortOrder = index
    }
    try modelContext.save()
  }

  /// One-time migration: installs from before `sortOrder` existed have every
  /// collection defaulted to `0`, which only ever happens to *all* of them at
  /// once here (reordering never produces that state for more than one row).
  /// Assigns order matching the old newest-first display so the migration is
  /// invisible instead of shuffling an existing library.
  func backfillSortOrderIfNeeded() throws {
    var descriptor = FetchDescriptor<Collection>()
    descriptor.sortBy = [SortDescriptor(\.createdAt, order: .reverse)]
    let collections = try modelContext.fetch(descriptor)
    guard collections.count > 1, collections.allSatisfy({ $0.sortOrder == 0 }) else { return }
    for (index, collection) in collections.enumerated() {
      collection.sortOrder = index
    }
    try modelContext.save()
  }

  /// Trims `rawName` and validates it before creating — `nil` means "nothing
  /// to create" (a blank/whitespace-only name), not an error.
  func createCollection(named rawName: String, notes: String = "") throws -> Collection? {
    let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }
    return try createCollection(name: trimmed, notes: notes)
  }

  func updateCollection(_ collection: Collection, name: String, notes: String) throws {
    collection.name = name
    collection.notes = notes
    collection.updatedAt = .now
    try modelContext.save()
  }

  func deleteCollection(_ collection: Collection) throws {
    modelContext.delete(collection)
    try modelContext.save()
  }

  func addPlace(to collection: Collection, name: String, notes: String, latitude: Double, longitude: Double, category: String = "overig", photoDatas: [Data] = []) throws -> Place {
    let place = Place(name: name, notes: notes, latitude: latitude, longitude: longitude, category: category)
    place.collection = collection
    collection.places = (collection.places ?? []) + [place]
    modelContext.insert(place)
    addPhotos(photoDatas, to: place)
    try modelContext.save()
    return place
  }

  func updatePlace(_ place: Place, name: String, notes: String, category: String, photoDatas: [Data]) throws {
    place.name = name
    place.notes = notes
    place.category = category
    place.updatedAt = .now
    for photo in place.photos ?? [] {
      modelContext.delete(photo)
    }
    place.photos = []
    addPhotos(photoDatas, to: place)
    try modelContext.save()
  }

  /// Caps at `Photo.maxPerPlace` even if a caller (e.g. importing a shared
  /// collection file) hands over more.
  private func addPhotos(_ photoDatas: [Data], to place: Place) {
    for (index, data) in photoDatas.prefix(Photo.maxPerPlace).enumerated() {
      let photo = Photo(data: data, sortOrder: index)
      photo.place = place
      place.photos = (place.photos ?? []) + [photo]
      modelContext.insert(photo)
    }
  }

  func deletePlace(_ place: Place) throws {
    modelContext.delete(place)
    try modelContext.save()
  }

  func movePlace(_ place: Place, to newCollection: Collection) throws {
    guard place.collection?.id != newCollection.id else { return }
    if let oldCollection = place.collection {
      oldCollection.places = (oldCollection.places ?? []).filter { $0.id != place.id }
    }
    place.collection = newCollection
    newCollection.places = (newCollection.places ?? []) + [place]
    place.updatedAt = .now
    try modelContext.save()
  }
}
