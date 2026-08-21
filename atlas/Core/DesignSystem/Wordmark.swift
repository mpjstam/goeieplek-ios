import SwiftUI

/// The "Goeieplek" logotype — solid dark navy letterforms, exported directly from
/// the design as `Wordmark.png` rather than hand-drawn. The source canvas carries
/// generous padding around the glyphs (a deliberate part of the export, not stray
/// whitespace to crop) — the padding is what keeps the wordmark reading as small
/// relative to `AtlasMark` in `SplashView`, without either view needing to know
/// the other's size.
struct Wordmark: View {
  var body: some View {
    Image("Wordmark")
      .resizable()
      .aspectRatio(contentMode: .fit)
      .accessibilityHidden(true)
      .accessibilityAddTraits(.isHeader)
  }
}
