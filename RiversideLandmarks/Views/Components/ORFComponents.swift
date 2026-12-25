import SwiftUI
import MapKit
import UIKit

/// Central links and app-share copy for Old Riverside Foundation.
enum ORFAppLinks {
    static let websiteURL = URL(string: "https://www.oldriverside.org")!
    static let joinURL = URL(string: "https://www.oldriverside.org/join")!
    static let donateURL = URL(string: "https://www.oldriverside.org/donate")!
    static let appLandingURL = URL(string: "https://www.oldriverside.org/landmarks")!
    static let yesterdaysURL = URL(string: "https://yesterdays.today")!
    static let instagramURL = URL(string: "https://www.instagram.com/oldriversidefoundation/")!
    static let facebookURL = URL(string: "https://www.facebook.com/OldRiversideFoundation/")!

    static func shareMessage(for landmark: Landmark) -> String {
        var parts = ["Explore \(landmark.name) (Riverside City Landmark #\(landmark.displayRef))"]
        if let address = landmark.address, !address.isEmpty {
            parts.append("at \(address)")
        }
        return "\(parts.joined(separator: " ")) in the Riverside Landmarks app by Old Riverside Foundation!"
    }

    static func shareMessage(for object: LandmarkObject) -> String {
        "Explore \(object.displayTitle) (City Landmark Object \(object.displayBadge)) in the Riverside Landmarks app by Old Riverside Foundation!"
    }
}

/// Reusable popup menu for selecting which custom route(s) a landmark belongs to,
/// plus creating a new custom route on the spot.
struct RoutePickerMenu<LabelView: View>: View {
    let landmark: Landmark
    @ViewBuilder let label: () -> LabelView

    @Environment(LandmarksStore.self) private var store
    @State private var showingNewRouteAlert = false
    @State private var newRouteName = ""

    var body: some View {
        Menu {
            ForEach(store.customRoutes) { route in
                let included = route.landmarkIds.contains(landmark.id)
                Button {
                    withAnimation(.snappy) {
                        store.toggleLandmark(landmark, inRoute: route.id)
                    }
                } label: {
                    if included {
                        Label(route.name, systemImage: "checkmark")
                    } else {
                        Text(route.name)
                    }
                }
            }

            Divider()

            Button {
                newRouteName = ""
                showingNewRouteAlert = true
            } label: {
                Label("New Custom Route…", systemImage: "plus")
            }
        } label: {
            label()
        }
        .alert("New Custom Route", isPresented: $showingNewRouteAlert) {
            TextField("Route name", text: $newRouteName)
            Button("Create & Add") {
                withAnimation(.snappy) {
                    _ = store.createCustomRoute(name: newRouteName, initialLandmark: landmark)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Create a custom route and add \(landmark.name) to it.")
        }
    }
}

/// Warm parchment (#E2DDCE) full-width action bar:
/// Visited? / Visited | Add to Route (custom route picker) | Favorite
struct LandmarkActionBar: View {
    let landmark: Landmark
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
                    Text(visited ? "Visited" : "Visited?")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
            }
            .buttonStyle(.plain)

            RoutePickerMenu(landmark: landmark) {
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

/// Compact radio-button style action bar for landmark rows in List view.
struct LandmarkRowActionButtons: View {
    let landmark: Landmark
    @Environment(LandmarksStore.self) private var store

    var body: some View {
        let visited = store.isVisited(landmark)
        let inRoute = store.isInRoute(landmark)
        let favorited = store.isFavorite(landmark)

        HStack(spacing: 16) {
            Button {
                withAnimation(.snappy) {
                    store.toggleVisited(landmark)
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: visited ? "largecircle.fill.circle" : "circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(visited ? Color.primary : HeritageTheme.orfOrange)
                    Text(visited ? "Visited" : "Visited?")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                }
            }
            .buttonStyle(.borderless)

            RoutePickerMenu(landmark: landmark) {
                HStack(spacing: 4) {
                    Image(systemName: inRoute ? "largecircle.fill.circle" : "circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HeritageTheme.orfOrange)
                    Text(inRoute ? "In Route" : "Add to Route")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                }
            }
            .buttonStyle(.borderless)

            Button {
                withAnimation(.snappy) {
                    store.toggleFavorite(landmark)
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: favorited ? "largecircle.fill.circle" : "circle")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(HeritageTheme.orfOrange)
                    Text("Favorite")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                }
            }
            .buttonStyle(.borderless)

            Spacer(minLength: 0)
        }
        .padding(.top, 4)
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
            Link(destination: ORFAppLinks.joinURL) {
                Text("JOIN US")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .tracking(2.2)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
            }

            Link(destination: ORFAppLinks.websiteURL) {
                Image("ORFSeal")
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .foregroundStyle(.primary)
                    .frame(width: 78, height: 78)
                    .accessibilityLabel("Old Riverside Foundation Website")
            }

            Link(destination: ORFAppLinks.donateURL) {
                Text("DONATE")
                    .font(.system(size: 15, weight: .medium, design: .serif))
                    .tracking(2.2)
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
        .background(HeritageTheme.orfFooterBackground)
    }
}

/// About This App screen (placeholders only — final copy to be supplied by ORF).
struct ORFAboutView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 22) {
                        placeholderSection(title: "Public Service Statement")
                        placeholderSection(title: "Acknowledgements & Credits")
                        placeholderSection(title: "Legal Disclaimer")

                        Divider()

                        VStack(alignment: .leading, spacing: 10) {
                            Text("HISTORICAL PHOTOGRAPHY")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(.secondary)

                            Link(destination: ORFAppLinks.yesterdaysURL) {
                                HStack(spacing: 10) {
                                    Image(systemName: "camera.viewfinder")
                                        .font(.body.weight(.semibold))
                                        .foregroundStyle(HeritageTheme.yesterdaysRed)
                                    Text("Yesterdays.today")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "arrow.up.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                }
                                .padding(12)
                                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("FOLLOW OLD RIVERSIDE FOUNDATION")
                                .font(.caption.weight(.bold))
                                .tracking(0.8)
                                .foregroundStyle(.secondary)

                            HStack(spacing: 12) {
                                Link(destination: ORFAppLinks.instagramURL) {
                                    HStack(spacing: 8) {
                                        SocialIconBadge(platform: .instagram)
                                        Text("Instagram")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }

                                Link(destination: ORFAppLinks.facebookURL) {
                                    HStack(spacing: 8) {
                                        SocialIconBadge(platform: .facebook)
                                        Text("Facebook")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 11)
                                    .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 22)

                    ORFFooterView()
                }
            }
            .background(Color(.systemBackground))
            .navigationTitle("About This App")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(HeritageTheme.orfOrange)
                }
            }
        }
    }

    private func placeholderSection(title: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline.weight(.bold))
                .foregroundStyle(.primary)
            Text("Placeholder — content coming soon.")
                .font(.subheadline)
                .italic()
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SocialIconBadge: View {
    enum Platform {
        case instagram
        case facebook
    }

    let platform: Platform

    var body: some View {
        switch platform {
        case .instagram:
            ZStack {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(HeritageTheme.orfOrange, lineWidth: 1.8)
                    .frame(width: 20, height: 20)
                Circle()
                    .strokeBorder(HeritageTheme.orfOrange, lineWidth: 1.6)
                    .frame(width: 9, height: 9)
                Circle()
                    .fill(HeritageTheme.orfOrange)
                    .frame(width: 2.5, height: 2.5)
                    .offset(x: 5, y: -5)
            }
            .accessibilityHidden(true)
        case .facebook:
            ZStack {
                Circle()
                    .fill(HeritageTheme.orfOrange)
                    .frame(width: 20, height: 20)
                Text("f")
                    .font(.system(size: 14, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .offset(x: 0.5, y: 0.5)
            }
            .accessibilityHidden(true)
        }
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
