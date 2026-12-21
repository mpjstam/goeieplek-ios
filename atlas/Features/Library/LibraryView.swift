import SwiftUI
import SwiftData
import UniformTypeIdentifiers
import OSLog
import UIKit

/// Screen 02 — Library. The home tab: your collections.
///
/// The navigation bar is hidden on this root screen because the design's header is
/// custom (mark + wordmark + two actions), which a native large title cannot express.
/// Pushed screens keep the native bar so the back button and interactive pop gesture
/// continue to work.
struct LibraryView: View {
  @Environment(\.modelContext) private var modelContext
  @State private var viewModel: CollectionsViewModel?
  @State private var newCollectionName = ""
  @State private var showingNewCollection = false
  @State private var showingCategories = false
  @State private var showingHelp = false
  @State private var navigationPath: [NavigationDestination] = []
  @State private var collectionPendingDeletion: Collection?
  @State private var isEditingCollections = false
  @State private var showingImporter = false
  @State private var importErrorMessage: String?

  var body: some View {
    NavigationStack(path: $navigationPath) {
      VStack(spacing: 0) {
        header
        AtlasDivider()
        content
      }
      .background(AtlasColor.background)
      .toolbar(.hidden, for: .navigationBar)
      .navigationDestination(for: NavigationDestination.self) { destination in
        switch destination {
        case .collection(let collection):
          CollectionDetailView(
            collection: collection,
            repository: CollectionsRepository(modelContext: modelContext),
            navigationPath: $navigationPath
          )
        case .place(let place):
          PlaceDetailView(
            place: place,
            repository: CollectionsRepository(modelContext: modelContext)
          )
        }
      }
      .sheet(isPresented: $showingCategories) {
        CategoriesView(repository: CategoriesRepository(modelContext: modelContext))
      }
      .sheet(isPresented: $showingHelp) {
        HelpView()
      }
      .sheet(isPresented: $showingNewCollection) { newCollectionSheet }
      .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.json]) { result in
        switch result {
        case .success(let url):
          importFile(from: url)
        case .failure(let error):
          AtlasLog.library.error("Import picker failed: \(error.localizedDescription, privacy: .public)")
          importErrorMessage = "Kon dit bestand niet openen."
        }
      }
      .alert("Importeren mislukt", isPresented: importErrorBinding) {
        Button("OK", role: .cancel) { importErrorMessage = nil }
      } message: {
        Text(importErrorMessage ?? "")
      }
    }
    .onAppear {
      if viewModel == nil {
        viewModel = CollectionsViewModel(modelContext: modelContext)
      } else {
        // Re-fetch on every appearance, not just the first — a collection
        // created elsewhere (e.g. Search tab's "New Collection" flow) won't
        // otherwise show up here until the app restarts, since `collections`
        // is a plain snapshot rather than a live query.
        viewModel?.loadCollections()
      }
    }
  }

  // MARK: - Header

  private var header: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack(spacing: 20) {
        if isEditingCollections || (viewModel?.collections.count ?? 0) > 1 {
          Button {
            isEditingCollections.toggle()
          } label: {
            Text(isEditingCollections ? "Gereed" : "Bewerken")
              .font(AtlasFont.body)
          }
        }

        Spacer()
        Button { showingHelp = true } label: {
          Image(systemName: "questionmark.circle")
            .font(.title3)
        }
        .accessibilityLabel("Help")

        Button { showingCategories = true } label: {
          Image(systemName: "tag")
            .font(.title3)
        }
        .accessibilityLabel("Categorieën beheren")

        Menu {
          Button {
            showingNewCollection = true
          } label: {
            Label("Nieuwe collectie", systemImage: "plus")
          }
          Button {
            showingImporter = true
          } label: {
            Label("Importeer…", systemImage: "square.and.arrow.down")
          }
          ShareLink(
            "Back-up van alle collecties…",
            item: SharedLibrary(viewModel?.collections ?? []),
            preview: SharePreview("Dearplace back-up")
          )
          .disabled(viewModel?.collections.isEmpty ?? true)
        } label: {
          Image(systemName: "plus")
            .font(.title3)
        }
        .accessibilityLabel("Collectie toevoegen")
      }
      .foregroundStyle(AtlasColor.text)

      HStack(spacing: 10) {
        Image("LogoMark")
          .accessibilityHidden(true)
        Text("Dearplace")
          .font(AtlasFont.wordmark)
          .foregroundStyle(AtlasColor.wordmark)
      }
    }
    .padding(.horizontal, AtlasSpacing.screenHorizontal)
    .padding(.top, AtlasSpacing.s)
    .padding(.bottom, 18)
  }

  // MARK: - Content

  @ViewBuilder
  private var content: some View {
    if let viewModel {
      if viewModel.collections.isEmpty {
        emptyState
      } else {
        collectionsList(viewModel.collections)
      }
    } else {
      ProgressView()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }

  /// A `List` rather than the `ScrollView`/`LazyVStack` used elsewhere in this
  /// screen family — `.swipeActions` only exists on `List` rows, and a hand-rolled
  /// swipe gesture is exactly the kind of custom control `Claude.md` says to avoid
  /// when a native one exists. Every row modifier below strips List's own chrome
  /// (insets, separator, background) so it still reads as the design's flat list;
  /// each row draws its own trailing `AtlasDivider` in its place.
  private func collectionsList(_ collections: [Collection]) -> some View {
    List {
      ForEach(collections) { collection in
        CollectionRow(
          collection: collection,
          coverImage: viewModel?.coverImage(for: collection),
          isEditingCollections: isEditingCollections,
          onTap: { navigationPath.append(.collection(collection)) },
          onSwipeDelete: { collectionPendingDeletion = collection }
        )
        .listRowInsets(EdgeInsets())
        .listRowSeparator(.hidden)
        .listRowBackground(AtlasColor.background)
      }
      .onMove { offsets, destination in
        viewModel?.moveCollections(fromOffsets: offsets, toOffset: destination)
      }
      .onDelete { offsets in
        guard let collection = offsets.first.map({ collections[$0] }) else { return }
        collectionPendingDeletion = collection
      }
    }
    .listStyle(.plain)
    .scrollContentBackground(.hidden)
    .environment(\.defaultMinListRowHeight, 0)
    .environment(\.editMode, .constant(isEditingCollections ? .active : .inactive))
    // A custom bottom sheet rather than `confirmationDialog`. iOS 26 renders
    // `confirmationDialog` as a popover with a callout arrow (a platform
    // change — it used to always be a plain bottom sheet on iPhone), and
    // `.presentationCompactAdaptation(.sheet)` doesn't override that for
    // confirmationDialog specifically. Since this one is anchored to the
    // whole list rather than a specific row (see the big comment on
    // `CollectionRow` for why), that arrow pointed at an arbitrary edge —
    // recreating the classic action-sheet look ourselves sidesteps the
    // arrow entirely instead of fighting to aim it.
    .sheet(
      isPresented: Binding(
        get: { collectionPendingDeletion != nil },
        set: { if !$0 { collectionPendingDeletion = nil } }
      )
    ) {
      if let collection = collectionPendingDeletion {
        DeleteConfirmationSheet(
          message: Self.deletionMessage(for: collection),
          onDelete: {
            viewModel?.deleteCollection(collection)
            collectionPendingDeletion = nil
          },
          onCancel: { collectionPendingDeletion = nil }
        )
        .presentationDetents([.height(180)])
        .presentationDragIndicator(.hidden)
        .presentationBackground(.clear)
      }
    }
  }

  // MARK: - Deletion

  /// `AtlasTag` takes a plain `String`, so this can't use `Text`'s automatic grammar
  /// agreement (`^[…](inflect:)`) — the pluralisation instead comes from marking this
  /// extracted string "Vary by Plural" in `Localizable.xcstrings`.
  fileprivate static func placeCount(_ count: Int) -> String {
    String(localized: "\(count) plekken")
  }

  fileprivate static func deletionMessage(for collection: Collection) -> String {
    let count = collection.places?.count ?? 0
    if count == 0 {
      return String(localized: "“\(collection.name)” verwijderen?")
    }
    return String(localized: "“\(collection.name)” en de \(placeCount(count)) erin verwijderen? Dit kan niet ongedaan gemaakt worden.")
  }

  private var emptyState: some View {
    VStack(spacing: AtlasSpacing.xl) {
      VStack(spacing: AtlasSpacing.s) {
        Text("Elke plek heeft een verhaal.")
          .font(AtlasFont.rowTitle)
          .foregroundStyle(AtlasColor.text)
          .multilineTextAlignment(.center)
        Text("Begin een collectie van de plekken die iets voor je betekenen.")
          .font(AtlasFont.body)
          .foregroundStyle(AtlasColor.textSecondary)
          .multilineTextAlignment(.center)
      }

      Button {
        showingNewCollection = true
      } label: {
        Text("Maak je eerste collectie")
          .font(AtlasFont.action)
          .foregroundStyle(AtlasColor.background)
          .padding(.horizontal, AtlasSpacing.xl)
          .padding(.vertical, AtlasSpacing.m)
          .background(AtlasColor.accent, in: Capsule())
          .overlay(
            Capsule().strokeBorder(
              AngularGradient(gradient: AtlasColor.rainbowRing, center: .center),
              lineWidth: 2
            )
          )
      }
      .buttonStyle(.plain)
    }
    .padding(.horizontal, AtlasSpacing.xl)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }

  // MARK: - Import

  private var importErrorBinding: Binding<Bool> {
    Binding(
      get: { importErrorMessage != nil },
      set: { if !$0 { importErrorMessage = nil } }
    )
  }

  /// `.fileImporter` hands back a security-scoped URL (the file may live in another
  /// app's iCloud container) — must bracket the read with start/stop or `Data(contentsOf:)`
  /// can fail silently. Tries a full-library backup first, falling back to a
  /// single shared collection — both are `.json`, so the picker can't tell them
  /// apart up front.
  private func importFile(from url: URL) {
    let didStartAccessing = url.startAccessingSecurityScopedResource()
    defer {
      if didStartAccessing { url.stopAccessingSecurityScopedResource() }
    }
    let categoriesRepository = CategoriesRepository(modelContext: modelContext)
    if let library = try? SharedLibrary.decode(from: url) {
      viewModel?.importLibrary(library, categoriesRepository: categoriesRepository)
      return
    }
    do {
      let shared = try SharedCollection.decode(from: url)
      viewModel?.importCollection(shared, categoriesRepository: categoriesRepository)
    } catch {
      importErrorMessage = error.localizedDescription
    }
  }

  // MARK: - New collection

  private var newCollectionSheet: some View {
    NavigationStack {
      Form {
        TextField("Naam van de collectie", text: $newCollectionName)
      }
      .navigationTitle("Nieuwe collectie")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("Annuleer") {
            showingNewCollection = false
            newCollectionName = ""
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          Button("Maak aan") {
            let trimmed = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            viewModel?.createCollection(name: trimmed)
            showingNewCollection = false
            newCollectionName = ""
          }
          .disabled(newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
    }
  }
}

/// One row in the collections list, as its own view purely for code
/// organization. The delete confirmation itself is *not* owned here — it's a
/// single, shared dialog at the `List` level (see `collectionsList`). A
/// per-row `confirmationDialog` triggered from this row's `swipeActions` was
/// tried and reverted: it hit a confirmed SwiftUI bug on this SDK where the
/// dialog force-dismisses itself (neither button tapped) and the List can
/// misrender an unrelated row as removed.
private struct CollectionRow: View {
  let collection: Collection
  let coverImage: UIImage?
  let isEditingCollections: Bool
  let onTap: () -> Void
  let onSwipeDelete: () -> Void

  var body: some View {
    Button(action: onTap) {
      content
    }
    .buttonStyle(.plain)
    .disabled(isEditingCollections)
    .swipeActions(edge: .trailing, allowsFullSwipe: true) {
      Button(role: .destructive, action: onSwipeDelete) {
        Label("Verwijder", systemImage: "trash")
      }
      // Otherwise it inherits the app's blue tint, despite the destructive role.
      .tint(.red)
      .accessibilityLabel("Verwijder \(collection.name)")
    }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top, spacing: AtlasSpacing.m) {
        if let coverImage {
          Image(uiImage: coverImage)
            .resizable()
            .scaledToFill()
            .frame(width: AtlasSpacing.thumbnail, height: AtlasSpacing.thumbnail)
            .clipped()
            .accessibilityHidden(true)
        }

        VStack(alignment: .leading, spacing: 6) {
          Text(collection.name)
            .font(AtlasFont.collectionRow)
            .foregroundStyle(AtlasColor.text)

          if !collection.notes.isEmpty {
            Text(collection.notes)
              .font(AtlasFont.body)
              .foregroundStyle(AtlasColor.textSecondary)
              .multilineTextAlignment(.leading)
          }

          AtlasTag(text: LibraryView.placeCount(collection.places?.count ?? 0), style: .outline)
            .padding(.top, 2)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, AtlasSpacing.screenHorizontal)
      .padding(.vertical, 18)

      AtlasDivider()
    }
    .contentShape(Rectangle())
  }
}

/// A hand-rolled recreation of the classic iOS action sheet — message +
/// destructive action grouped in one rounded card, Cancel as its own card
/// below — presented as a small bottom sheet instead of `confirmationDialog`.
/// No arrow, no anchor to aim: it always just sits at the bottom.
private struct DeleteConfirmationSheet: View {
  let message: String
  let onDelete: () -> Void
  let onCancel: () -> Void

  var body: some View {
    VStack(spacing: 8) {
      VStack(spacing: 0) {
        Text(message)
          .font(.footnote)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
          .padding(.horizontal, 16)
          .padding(.vertical, 14)

        Divider()

        Button(role: .destructive, action: onDelete) {
          Text("Verwijder")
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
      }
      .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))

      Button(action: onCancel) {
        Text("Annuleer")
          .fontWeight(.semibold)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
      }
      .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
    .padding(.horizontal, 8)
    .padding(.top, 8)
  }
}
