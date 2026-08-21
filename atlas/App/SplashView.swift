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
/// that by construction. Mark and wordmark positions are still transcribed from
/// the design (`Splash.svg`; see `AtlasMark` for how the mark itself is built) —
/// the outer SVG frame is 417×822 with the actual screen content living inside a
/// 361×771 inset at (26, 24); `point(_:_:)` maps that design space onto whatever
/// size this view actually renders at.
///
/// `LaunchScreen.storyboard` (the system-rendered screen shown before this view ever
/// runs) is solid blue with no mark or wordmark — it can't load the bundled display
/// font, so any text or logo placed there would either flash in the wrong font or
/// pop in a beat before this view takes over. The background image's top color is
/// close enough to the launch screen's blue that the handoff still reads as smooth
/// once the mark and wordmark fade in.
struct SplashView: View {
  @State private var isVisible = false

  var body: some View {
    GeometryReader { geometry in
      let scaleX = geometry.size.width / 361
      let scaleY = geometry.size.height / 771
      let point: (CGFloat, CGFloat) -> CGPoint = { x, y in
        CGPoint(x: (x - 26) * scaleX, y: (y - 24) * scaleY)
      }

      ZStack {
        Image("SplashBackground")
          .resizable()
          .frame(width: geometry.size.width, height: geometry.size.height)

        VStack(spacing: 4 * scaleY) {
          AtlasMark(style: .splash)
            .frame(width: 95 * scaleX, height: 98 * scaleY)
          Wordmark()
            .frame(width: 260 * scaleX)
        }
        .position(point(207.5, 295))
      }
      .opacity(isVisible ? 1 : 0)
    }
    .ignoresSafeArea()
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Goeieplek")
    .onAppear {
      withAnimation(.easeOut(duration: 0.3)) {
        isVisible = true
      }
    }
  }
}
