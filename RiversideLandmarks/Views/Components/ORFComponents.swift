import SwiftUI
import MapKit
import UIKit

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

/// Opt-in Apple Calendar subscription section for Old Riverside Foundation Events.
/// Launches the native iOS Calendar subscription confirmation sheet via `webcal://`
/// without requesting EventKit permissions or accessing users' personal calendars.
struct ORFEventsCalendarSection: View {
    static let calendarName = "Old Riverside Foundation Events"
    static let caption = "See upcoming ORF events including Salvage Saturday, hands-on workshops, and our annual Vintage Home Tour in your Apple Calendar."

    /// Live Google Calendar iCal feed over `webcal://` so iOS subscribes to updates
    /// (additions, changes, cancellations) rather than importing static events.
    static let webcalURL = URL(
        string: "webcal://calendar.google.com/calendar/ical/3f58ed25f5b454371a469dcc6e55f61097cdd62db26366ee89f6d15773845320%40group.calendar.google.com/public/basic.ics"
    )!

    /// Web fallback if Apple Calendar is unavailable (e.g. deleted by user or Simulator).
    static let googleCalendarWebURL = URL(
        string: "https://calendar.google.com/calendar/u/0?cid=M2Y1OGVkMjVmNWI0NTQzNzFhNDY5ZGNjNmU1NWY2MTA5N2NkZDYyZGIyNjM2NmVlODlmNmQxNTc3Mzg0NTMyMEBncm91cC5jYWxlbmRhci5nb29nbGUuY29t"
    )!

    @Environment(\.openURL) private var openURL
    @State private var showingFallbackAlert = false
    @State private var copiedLink = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                Image(systemName: "calendar")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(
                        HeritageTheme.orfCalendarOrange,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("EVENTS CALENDAR")
                        .font(.caption.weight(.heavy))
                        .tracking(0.8)
                        .foregroundStyle(HeritageTheme.orfCalendarOrange)

                    Text(Self.calendarName)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                }
            }

            Text(Self.caption)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                subscribeInAppleCalendar()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "calendar.badge.plus")
                        .font(.subheadline.weight(.semibold))
                    Text("Subscribe in Apple Calendar")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    HeritageTheme.orfCalendarOrange,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .padding(.top, 2)

            if copiedLink {
                Label("Subscription link copied to clipboard.", systemImage: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundStyle(HeritageTheme.orfCalendarOrange)
            } else {
                Text("Live calendar subscription — updates automatically in Apple Calendar.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground))
        .alert("Apple Calendar Unavailable", isPresented: $showingFallbackAlert) {
            Button("Copy Subscription Link") {
                UIPasteboard.general.string = Self.webcalURL.absoluteString
                copiedLink = true
            }
            Button("Open in Browser") {
                openURL(Self.googleCalendarWebURL)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Install Apple Calendar to subscribe directly, or copy the webcal link to add \"\(Self.calendarName)\" to another calendar app.")
        }
    }

    private func subscribeInAppleCalendar() {
        copiedLink = false
        openURL(Self.webcalURL) { accepted in
            if !accepted {
                showingFallbackAlert = true
            }
        }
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
