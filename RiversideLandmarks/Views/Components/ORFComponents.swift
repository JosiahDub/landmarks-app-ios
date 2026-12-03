import SwiftUI
import MapKit

/// Warm parchment (#E2DDCE) full-width action bar from Figma:
/// Visited | Add to Route | Favorite
struct LandmarkActionBar: View {
    let landmark: Landmark
    var useVisitPrompt: Bool = false
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        let visited = store.isVisited(landmark)
        let inRoute = store.isInRoute(landmark)
        let favorited = store.isFavorite(landmark)

        HStack(spacing: 0) {
            Button {
                withAnimation(.snappy) {
                    store.toggleVisited(landmark)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: visited ? "checkmark.circle.fill" : "checkmark.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(visited ? Color.primary : HeritageTheme.orfOrange)
                    Text(visited ? "Visited" : (useVisitPrompt ? "Visit" : "Visited"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy) {
                    store.toggleRoute(landmark)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: inRoute ? "checkmark.circle.fill" : "plus.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(HeritageTheme.orfOrange)
                    Text(inRoute ? "In Route" : "Add to Route")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.snappy) {
                    store.toggleFavorite(landmark)
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: favorited ? "heart.fill" : "heart")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(HeritageTheme.orfOrange)
                    Text("Favorite")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 8)
        .background(HeritageTheme.orfParchment)
    }
}

/// Old Riverside Foundation 1979 footer matching the Figma design
struct ORFFooterView: View {
    var body: some View {
        HStack {
            if let joinURL = URL(string: "https://www.oldriverside.org/membership") {
                Link(destination: joinURL) {
                    Text("JOIN US")
                        .font(.system(size: 15, weight: .medium, design: .serif))
                        .tracking(2.2)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                }
            }

            Image("ORFSeal")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .foregroundStyle(.primary)
                .frame(width: 78, height: 78)
                .accessibilityLabel("Old Riverside Foundation, 1979")

            if let donateURL = URL(string: "https://www.oldriverside.org/donate") {
                Link(destination: donateURL) {
                    Text("DONATE")
                        .font(.system(size: 15, weight: .medium, design: .serif))
                        .tracking(2.2)
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
        .background(HeritageTheme.orfFooterBackground)
    }
}

/// Previous | Share | Next bar matching Figma's Landmark Detail footer navigation
struct LandmarkPrevShareNextBar: View {
    let previousLandmark: Landmark?
    let nextLandmark: Landmark?
    let shareText: String
    let shareURL: URL?
    let onSelect: (Landmark) -> Void

    var body: some View {
        HStack {
            if let prev = previousLandmark {
                Button {
                    onSelect(prev)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.left.circle")
                            .font(.system(size: 28, weight: .regular))
                            .foregroundStyle(HeritageTheme.orfOrange)
                        Text(prev.displayRef)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Spacer().frame(maxWidth: .infinity)
            }

            if let shareURL {
                ShareLink(item: shareURL, subject: Text(shareText), message: Text(shareText)) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(HeritageTheme.orfOrange)
                }
                .frame(maxWidth: .infinity)
            } else {
                ShareLink(item: shareText) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(HeritageTheme.orfOrange)
                }
                .frame(maxWidth: .infinity)
            }

            if let next = nextLandmark {
                Button {
                    onSelect(next)
                } label: {
                    HStack(spacing: 8) {
                        Text(next.displayRef)
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.primary)
                        Image(systemName: "arrow.right.circle")
                            .font(.system(size: 28, weight: .regular))
                            .foregroundStyle(HeritageTheme.orfOrange)
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                Spacer().frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }
}

/// Embedded interactive mini-map for LandmarkDetailView showing the selected black pin
/// and nearby orange Riverside landmark pins just like the Figma design.
struct LandmarkMiniMapView: UIViewRepresentable {
    let landmark: Landmark
    let nearbyLandmarks: [Landmark]
    let onTapLandmark: (Landmark) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.preferredConfiguration = MKStandardMapConfiguration(elevationStyle: .flat)
        mapView.isRotateEnabled = false
        mapView.isPitchEnabled = false
        mapView.register(LandmarkPinAnnotationView.self, forAnnotationViewWithReuseIdentifier: LandmarkPinAnnotationView.reuseID)
        configure(mapView)
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        context.coordinator.parent = self
        if context.coordinator.lastLandmarkId != landmark.id {
            context.coordinator.lastLandmarkId = landmark.id
            configure(mapView)
        }
    }

    private func configure(_ mapView: MKMapView) {
        mapView.removeAnnotations(mapView.annotations)
        let region = MKCoordinateRegion(
            center: landmark.coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.0045, longitudeDelta: 0.0045)
        )
        mapView.setRegion(region, animated: false)

        var seen = Set<String>()
        var annotations: [LandmarkAnnotation] = []
        for lm in [landmark] + nearbyLandmarks where !seen.contains(lm.id) {
            seen.insert(lm.id)
            annotations.append(LandmarkAnnotation(landmark: lm))
        }
        mapView.addAnnotations(annotations)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: LandmarkMiniMapView
        var lastLandmarkId: String?

        init(parent: LandmarkMiniMapView) {
            self.parent = parent
            self.lastLandmarkId = parent.landmark.id
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let lmAnn = annotation as? LandmarkAnnotation else { return nil }
            let view = mapView.dequeueReusableAnnotationView(
                withIdentifier: LandmarkPinAnnotationView.reuseID,
                for: lmAnn
            ) as! LandmarkPinAnnotationView
            view.configure(for: lmAnn.landmark, isSelected: lmAnn.landmark.id == parent.landmark.id)
            return view
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let lmAnn = view.annotation as? LandmarkAnnotation else { return }
            mapView.deselectAnnotation(lmAnn, animated: false)
            let tapped = lmAnn.landmark
            DispatchQueue.main.async {
                self.parent.onTapLandmark(tapped)
            }
        }
    }
}
