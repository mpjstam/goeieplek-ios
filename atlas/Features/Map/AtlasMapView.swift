import SwiftUI
import MapKit

/// Wraps `MKMapView` directly instead of using SwiftUI's `Map` view.
///
/// This is a workaround for a confirmed platform bug, not a style choice:
/// SwiftUI's `Map` resets the app's custom `UITabBarAppearance` (font
/// included) for as long as it's on screen, and no modifier can prevent it —
/// see developer.apple.com/forums/thread/751297. `MKMapView` via
/// `UIViewRepresentable` doesn't touch the shared tab bar appearance at all.
struct AtlasMapView: UIViewRepresentable {
  let places: [Place]
  @Binding var selectedPlaceID: String?

  /// A one-shot camera move request. `MapTabView` sets this to recenter the
  /// map (e.g. focusing a place shared from another tab); the coordinator
  /// consumes it and resets it to `nil` so it doesn't fight the user's own
  /// panning/zooming on every view update.
  @Binding var pendingRegion: MKCoordinateRegion?

  func makeUIView(context: Context) -> MKMapView {
    let mapView = MKMapView()
    mapView.delegate = context.coordinator
    return mapView
  }

  func updateUIView(_ mapView: MKMapView, context: Context) {
    let existing = mapView.annotations.compactMap { $0 as? PlaceAnnotation }
    let existingIDs = Set(existing.map(\.placeID))
    let newIDs = Set(places.map(\.id))

    if existingIDs != newIDs {
      mapView.removeAnnotations(existing)
      let annotations = places.map { PlaceAnnotation(place: $0) }
      mapView.addAnnotations(annotations)

      // Mirrors the SwiftUI `Map`'s old `.automatic` position: fit to show
      // every place the first time any are loaded, then leave the user's
      // own framing alone on subsequent data changes.
      if !context.coordinator.hasFitInitialAnnotations && !annotations.isEmpty {
        context.coordinator.hasFitInitialAnnotations = true
        mapView.showAnnotations(annotations, animated: false)
      }
    }

    if let pendingRegion {
      mapView.setRegion(pendingRegion, animated: true)
      DispatchQueue.main.async { self.pendingRegion = nil }
    }
  }

  func makeCoordinator() -> Coordinator {
    Coordinator(self)
  }

  final class Coordinator: NSObject, MKMapViewDelegate {
    let parent: AtlasMapView
    var hasFitInitialAnnotations = false

    init(_ parent: AtlasMapView) {
      self.parent = parent
    }

    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
      guard let annotation = annotation as? PlaceAnnotation else { return nil }
      let identifier = "PlaceMarker"
      let view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
        ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: identifier)
      view.annotation = annotation
      view.markerTintColor = UIColor(AtlasColor.categoryTagColors(for: annotation.category).foreground)
      view.canShowCallout = false
      return view
    }

    func mapView(_ mapView: MKMapView, didSelect annotation: MKAnnotation) {
      guard let annotation = annotation as? PlaceAnnotation else { return }
      parent.selectedPlaceID = annotation.placeID
      mapView.deselectAnnotation(annotation, animated: false)
    }
  }
}

/// `MKAnnotation` for one place — the identity `MKMapView` diffs against and
/// hands back through its delegate callbacks.
private final class PlaceAnnotation: NSObject, MKAnnotation {
  let placeID: String
  let category: String
  let coordinate: CLLocationCoordinate2D
  let title: String?

  init(place: Place) {
    self.placeID = place.id
    self.category = place.category
    self.coordinate = place.coordinate
    self.title = place.name
  }
}
