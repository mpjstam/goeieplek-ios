import SwiftUI

/// A labelled field from the design: a small caption above the control.
///
/// The design lays fields out flat on the page rather than in grouped, rounded
/// `Form` sections, which would contradict the square-cornered language.
struct AtlasFormField<Content: View>: View {
  let label: Text
  @ViewBuilder var content: Content

  /// For static chrome labels ("Notities", "Categorie", …) — participates in
  /// String Catalog extraction and localization, same as `Text` itself.
  init(label: LocalizedStringKey, @ViewBuilder content: () -> Content) {
    self.label = Text(label)
    self.content = content()
  }

  /// For a label whose text is computed at runtime (e.g. a photo count) —
  /// the caller is responsible for localizing the value itself.
  init(label: String, @ViewBuilder content: () -> Content) {
    self.label = Text(label)
    self.content = content()
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      label
        .font(AtlasFont.caption)
        .foregroundStyle(AtlasColor.text.opacity(0.7))
      content
    }
  }
}

extension View {
  /// The design's input chrome: surface fill, hairline border, square corners.
  func atlasInputBackground() -> some View {
    self
      .padding(.horizontal, 10)
      .padding(.vertical, 6)
      .background(AtlasColor.surface)
      .overlay(Rectangle().strokeBorder(AtlasColor.divider, lineWidth: 1))
  }
}
