import UIKit

/// Downscales and re-compresses photos before they're stored, so a place's
/// photos stay small on disk and — now that CloudKit sync is on — sync fast.
/// Nothing in the app ever displays a photo larger than 190pt tall
/// (`PlaceDetailView`), so a full-resolution original (routinely several MB
/// on a modern iPhone) buys nothing but slower syncs and more storage.
///
/// `nonisolated` because callers run this inside `Task.detached` to keep the
/// decode/downscale off the main actor — without it, the project's
/// `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor` setting would implicitly tie
/// every member to the main actor and defeat that.
nonisolated enum PhotoCompression {
  /// Comfortably larger than any on-screen use, including a 3x Retina
  /// display at the app's largest photo size — not tuned to today's exact
  /// layout so it doesn't need revisiting if a screen grows later.
  private static let maxDimension: CGFloat = 1600
  private static let jpegQuality: CGFloat = 0.7

  /// Returns re-encoded JPEG data, or the original data if it couldn't be
  /// decoded as an image (caller stores whatever it gets back either way).
  static func downscaledJPEG(from data: Data) -> Data {
    // `preparingThumbnail(of:)` decodes and downscales together, off the
    // calling thread — it never materializes the full-resolution image in
    // memory the way `UIImage(data:).jpegData(...)` after a manual resize
    // would, which matters for the large originals this exists to shrink.
    guard let original = UIImage(data: data) else { return data }
    let scale = min(1, maxDimension / max(original.size.width, original.size.height))
    let targetSize = CGSize(width: original.size.width * scale, height: original.size.height * scale)
    guard let thumbnail = original.preparingThumbnail(of: targetSize) else { return data }
    return thumbnail.jpegData(compressionQuality: jpegQuality) ?? data
  }
}
