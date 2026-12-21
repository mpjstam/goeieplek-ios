import SwiftUI

/// Screen 01 — Splash.
///
/// The background — gradient sky plus the rainbow arc — is a single flat image
/// (`SplashBackground`, exported straight from the design's `bg.svg`) rather than
/// hand-drawn `Canvas` paths: the rainbow's bands are rotated, elongated ellipses
/// in the source, which `Canvas`'s radial gradients can only approximate as
/// circles — close, but visibly off at the band edges, and a from-scratch replay
/// of the true elliptical math turned out to be both risky (an extreme axis ratio
/// on one of the small corner bands blew up into an unbounded fill and hung the
/// app on launch) and still an approximation. A raster export sidesteps all of
/// that by construction.
///
/// The logo — heart, ring and wordmark — is likewise one flat image (`Logotype`,
/// rendered at 6x from the design's 261×150 `logotype.svg`), because its angular
/// gradient and outside stroke don't survive Xcode's SVG import. Its position
/// is transcribed from the 361×771 design frame, where its top-left sits at (50, 173).
///
/// `LaunchScreen.storyboard` (the system-rendered screen shown before this view ever
/// runs) is solid blue with no mark or wordmark — it can't load the bundled display
/// font, so any text or logo placed there would either flash in the wrong font or
/// pop in a beat before this view takes over. The background image's top color is
/// close enough to the launch screen's blue that the handoff still reads as smooth
/// once the logo fades in.
struct SplashView: View {
  @State private var isVisible = false

  var body: some View {
    GeometryReader { geometry in
      let scaleX = geometry.size.width / 361
      let scaleY = geometry.size.height / 771
      // Uniform, so the logo keeps its proportions on iPad's wider screen.
      let logoScale = min(scaleX, scaleY)

      ZStack {
        // Always fully opaque — this is what covers the tab content
        // underneath the instant the view mounts. Only the logo
        // fades in; if the whole ZStack faded in instead, this view would be
        // briefly transparent and let the already-mounted TabView flash
        // through before the splash covered it.
        Image("SplashBackground")
          .resizable()
          .frame(width: geometry.size.width, height: geometry.size.height)

        Image("Logotype")
          .resizable()
          .frame(width: 261 * logoScale, height: 150 * logoScale)
          .position(x: 180.5 * scaleX, y: 248 * scaleY)
          .opacity(isVisible ? 1 : 0)
      }
    }
    .ignoresSafeArea()
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Dearplace")
    .onAppear {
      withAnimation(.easeOut(duration: 0.3)) {
        isVisible = true
      }
    }
  }
}
