import SwiftUI
import MapKit

struct LandmarkObjectDetailView: View {
    let object: LandmarkObject
    @Environment(LandmarksStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var currentObject: LandmarkObject
    @State private var showReferences = false

    init(object: LandmarkObject) {
        self.object = object
        self._currentObject = State(initialValue: object)
    }

    private var badgeColor: Color {
        HeritageTheme.objectBadgeColor(for: currentObject)
    }

    private var resolvedDescription: String? {
        let custom = currentObject.description.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        if let wd = currentObject.wikidataDescription?.trimmingCharacters(in: .whitespacesAndNewlines), !wd.isEmpty {
            return wd
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("top")

                        heroSection

                        VStack(alignment: .leading, spacing: 14) {
                            statusBannerIfNeeded
                            titleAndMetadataBlock
                            descriptionBlock
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 18)

                        relatedLandmarkBannerIfNeeded

                        locationMapSection

                        locationHistorySection

                        referencesSection

                        prevShareNextBar(proxy: proxy)

                        ORFFooterView()
                    }
                }
            }
            .background(Color(.systemBackground))
            .navigationTitle("Landmark Object")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(HeritageTheme.objectTeal)
                }
            }
            .onChange(of: object.id) { _, _ in
                currentObject = object
            }
        }
    }

    private func switchToObject(_ next: LandmarkObject, proxy: ScrollViewProxy) {
        currentObject = next
        store.selectedObject = next
        withAnimation(.easeOut(duration: 0.2)) {
            proxy.scrollTo("top", anchor: .top)
        }
    }

    // MARK: - Hero

    @ViewBuilder
    private var heroSection: some View {
        if let urlStr = currentObject.imageUrl, let url = URL(string: urlStr) {
            ZStack(alignment: .bottomLeading) {
                Color(.secondarySystemBackground)
                    .frame(maxWidth: .infinity)
                    .frame(height: 245)
                    .overlay {
                        CachedRemoteImage(url: url) {
                            Image(systemName: currentObject.sfSymbol)
                                .font(.largeTitle)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .clipped()

                LinearGradient(
                    colors: [.clear, .black.opacity(0.45)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                HStack(spacing: 8) {
                    Text(currentObject.displayBadge)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(badgeColor, in: Capsule())

                    if let type = currentObject.objectType, !type.isEmpty {
                        Text(type)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.95))
                    }
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 14)
            }
        } else {
            ZStack {
                LinearGradient(
                    colors: [
                        badgeColor.opacity(0.16),
                        HeritageTheme.orfParchment.opacity(0.75)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(maxWidth: .infinity)
                .frame(height: 150)

                VStack(spacing: 10) {
                    Image(systemName: currentObject.sfSymbol)
                        .font(.system(size: 38, weight: .semibold))
                        .foregroundStyle(badgeColor)

                    HStack(spacing: 8) {
                        Text(currentObject.displayBadge)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(badgeColor, in: Capsule())

                        if let type = currentObject.objectType, !type.isEmpty {
                            Text(type)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    // MARK: - Status Banner

    @ViewBuilder
    private var statusBannerIfNeeded: some View {
        if currentObject.status == .missing {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.title3)
                    .foregroundStyle(HeritageTheme.objectMissingAmber)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Location Unknown")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(HeritageTheme.objectMissingAmber)

                    let detail: String = {
                        var text = "This designated City Landmark Object is currently missing."
                        if let former = currentObject.formerLocationName, !former.isEmpty {
                            if let since = currentObject.formattedMissingSince {
                                text += " Last known at \(former) (missing since \(since))."
                            } else {
                                text += " Last known at \(former)."
                            }
                        }
                        return text
                    }()

                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(HeritageTheme.objectMissingAmber.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(HeritageTheme.objectMissingAmber.opacity(0.35), lineWidth: 1)
            )
        } else if currentObject.status == .delisted {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.title3)
                    .foregroundStyle(HeritageTheme.objectDelistedGray)

                VStack(alignment: .leading, spacing: 4) {
                    let heading = currentObject.formattedDelistedDate.map { "Delisted • \($0)" } ?? "Delisted Landmark Object"
                    Text(heading)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(HeritageTheme.objectDelistedGray)

                    Text("This object was removed from the City of Riverside register and relocated out of state. Only its former Riverside site at Fairmount Park is shown for historical reference.")
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(HeritageTheme.objectDelistedGray.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(HeritageTheme.objectDelistedGray.opacity(0.3), lineWidth: 1)
            )
        }
    }

    // MARK: - Title & Metadata

    private var titleAndMetadataBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(currentObject.displayTitle)
                    .font(.system(size: 27, weight: .bold))
                    .foregroundStyle(.primary)

                if let alt = currentObject.alternateSubtitleName {
                    Text("(\(alt))")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                if let inv = currentObject.inventoryNumber, !inv.isEmpty {
                    Text("City of Riverside Landmark Object \(inv)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                } else {
                    Text("City of Riverside Landmark Object (Unnumbered)")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                }

                if let designated = currentObject.formattedDesignationDate {
                    Text("Designated \(designated)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                if currentObject.status == .active {
                    Text(currentObject.locationSummary)
                        .font(.system(size: 16))
                        .foregroundStyle(.primary)
                }

                let metaParts: [String] = [
                    currentObject.year,
                    currentObject.creator,
                    currentObject.objectType
                ].compactMap { val in
                    let trimmed = val?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    return trimmed.isEmpty ? nil : trimmed
                }

                if !metaParts.isEmpty {
                    Text(metaParts.joined(separator: " • "))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(HeritageTheme.objectTeal)
                        .padding(.top, 2)
                }
            }
        }
    }

    // MARK: - Description

    @ViewBuilder
    private var descriptionBlock: some View {
        if let text = resolvedDescription {
            Text(text)
                .font(.system(size: 17))
                .foregroundStyle(.primary)
                .lineSpacing(4)
                .padding(.top, 4)
        }
    }

    // MARK: - Related Landmark Cross-Link

    private var relatedLandmark: (landmark: Landmark, subtitle: String)? {
        if currentObject.isMissionInnCollection, let missionInn = store.landmark(withRefNumber: 1) {
            let sub = currentObject.status == .missing
                ? "Last known location • Landmark #1"
                : "Part of the Mission Inn Collection • Landmark #1"
            return (missionInn, sub)
        }
        if currentObject.objectNumber == 27, let fairmount = store.landmark(withRefNumber: 69) {
            return (fairmount, "Former Riverside site • Landmark #69")
        }
        if currentObject.objectNumber == 1, let grant = store.landmark(withRefNumber: 38) {
            return (grant, "Located at Grant School • Landmark #38")
        }
        if currentObject.objectNumber == 2, let museum = store.landmark(withRefNumber: 11) {
            return (museum, "Located at Museum of Riverside • Landmark #11")
        }
        if (currentObject.objectNumber == 9 || currentObject.objectNumber == 28),
           let seventhSt = store.landmark(withRefNumber: 40) {
            return (seventhSt, "Seventh Street / Mission Inn Ave • Landmark #40")
        }
        return nil
    }

    @ViewBuilder
    private var relatedLandmarkBannerIfNeeded: some View {
        if let related = relatedLandmark {
            Button {
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                    store.openDetail(for: related.landmark)
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "building.columns.fill")
                        .font(.title3)
                        .foregroundStyle(HeritageTheme.orfOrange)
                        .frame(width: 38, height: 38)
                        .background(HeritageTheme.orfOrange.opacity(0.14), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(related.landmark.name)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                        Text(related.subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(HeritageTheme.orfParchment)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Mini-Map & Map Actions

    @ViewBuilder
    private var locationMapSection: some View {
        if !currentObject.coordinates.isEmpty {
            VStack(spacing: 0) {
                HStack {
                    Label(
                        currentObject.isFormerCoordinate
                            ? "Former Riverside Site (\(currentObject.formerLocationName ?? "Fairmount Park"))"
                            : (currentObject.coordinates.count > 1 ? "Locations (\(currentObject.coordinates.count) Sites)" : "Location in Riverside"),
                        systemImage: currentObject.isFormerCoordinate ? "clock.arrow.circlepath" : "mappin.and.ellipse"
                    )
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(currentObject.isFormerCoordinate ? HeritageTheme.objectDelistedGray : HeritageTheme.objectTeal)
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 8)

                ObjectMiniMapView(object: currentObject)
                    .frame(height: 185)

                HStack(spacing: 0) {
                    Button {
                        store.focusOnMap(object: currentObject)
                        dismiss()
                    } label: {
                        Label("View on Map", systemImage: "map")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)

                    if currentObject.status == .active, let primary = currentObject.primaryCoordinate {
                        Divider()
                            .frame(height: 22)

                        Button {
                            openDirectionsInAppleMaps(coordinate: primary, name: currentObject.displayTitle)
                        } label: {
                            Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(HeritageTheme.orfParchment)
            }
        } else if currentObject.isMissionInnCollection && currentObject.status == .active {
            HStack(spacing: 0) {
                Button {
                    store.focusOnMap(object: currentObject)
                    dismiss()
                } label: {
                    Label("Locate Mission Inn", systemImage: "map")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)

                Divider()
                    .frame(height: 22)

                Button {
                    openDirectionsInAppleMaps(coordinate: store.missionInnCoordinate, name: "Mission Inn (\(currentObject.displayTitle))")
                } label: {
                    Label("Directions", systemImage: "arrow.triangle.turn.up.right.diamond")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
            }
            .background(HeritageTheme.orfParchment.opacity(0.6))
        }
    }

    private func openDirectionsInAppleMaps(coordinate: CLLocationCoordinate2D, name: String) {
        let placemark = MKPlacemark(coordinate: coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = name
        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    // MARK: - Location History Timeline

    @ViewBuilder
    private var locationHistorySection: some View {
        if currentObject.locationHistory.count > 1 {
            VStack(alignment: .leading, spacing: 10) {
                Label("Location History", systemImage: "clock.arrow.circlepath")
                    .font(.caption.weight(.bold))
                    .textCase(.uppercase)
                    .foregroundStyle(HeritageTheme.objectTeal)

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(currentObject.locationHistory.enumerated()), id: \.element.id) { idx, entry in
                        HStack(alignment: .top, spacing: 10) {
                            VStack(spacing: 0) {
                                Circle()
                                    .fill(entry.isUnknown ? HeritageTheme.objectMissingAmber : HeritageTheme.objectTeal)
                                    .frame(width: 10, height: 10)
                                    .padding(.top, 4)
                                if idx < currentObject.locationHistory.count - 1 {
                                    Rectangle()
                                        .fill(Color(.separator))
                                        .frame(width: 1.5, height: 22)
                                }
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(entry.isUnknown ? HeritageTheme.objectMissingAmber : .primary)
                                if let period = entry.formattedPeriod {
                                    Text(period)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
        }
    }

    // MARK: - Open Data & References

    private var referencesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup("Open Data & References", isExpanded: $showReferences) {
                VStack(alignment: .leading, spacing: 10) {
                    if let wiki = currentObject.wikipediaUrl, let url = URL(string: wiki) {
                        Link(destination: url) {
                            Label("Wikipedia Article", systemImage: "book.closed")
                                .font(.subheadline)
                        }
                    }
                    if let url = URL(string: currentObject.wikidataUrl) {
                        Link(destination: url) {
                            Label("Wikidata (\(currentObject.wikidataId))", systemImage: "cylinder.split.1x2")
                                .font(.subheadline)
                        }
                    }
                }
                .foregroundStyle(HeritageTheme.objectTeal)
                .padding(.top, 8)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    // MARK: - Previous | Share | Next Bar

    private func prevShareNextBar(proxy: ScrollViewProxy) -> some View {
        let prev = store.previousObject(before: currentObject)
        let next = store.nextObject(after: currentObject)
        let shareTitle = "Riverside City Landmark Object \(currentObject.displayBadge): \(currentObject.displayTitle)"
        let shareURL = currentObject.wikipediaUrl.flatMap(URL.init) ?? URL(string: currentObject.wikidataUrl)

        return HStack(spacing: 0) {
            Button {
                if let prev { switchToObject(prev, proxy: proxy) }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                    Text("Previous")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(prev == nil ? Color.secondary.opacity(0.45) : Color.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
            }
            .buttonStyle(.plain)
            .disabled(prev == nil)

            Divider().frame(height: 22)

            if let shareURL {
                ShareLink(item: shareURL, subject: Text(shareTitle), message: Text(shareTitle)) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                }
                .buttonStyle(.plain)
            }

            Divider().frame(height: 22)

            Button {
                if let next { switchToObject(next, proxy: proxy) }
            } label: {
                HStack(spacing: 4) {
                    Text("Next")
                    Image(systemName: "chevron.right")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(next == nil ? Color.secondary.opacity(0.45) : Color.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
            }
            .buttonStyle(.plain)
            .disabled(next == nil)
        }
        .background(HeritageTheme.orfParchment)
    }
}

// MARK: - Lightweight Embedded Mini-Map for Object Coordinates

private struct ObjectMiniMapView: View {
    let object: LandmarkObject

    private var mapPosition: MapCameraPosition {
        guard !object.coordinates.isEmpty else {
            return .region(MKCoordinateRegion(
                center: LocationManager.defaultMapCenter,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            ))
        }
        if object.coordinates.count == 1, let only = object.coordinates.first {
            return .region(MKCoordinateRegion(
                center: only.clCoordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
            ))
        }
        let lats = object.coordinates.map(\.lat)
        let lons = object.coordinates.map(\.lon)
        let centerLat = ((lats.min() ?? 0) + (lats.max() ?? 0)) / 2
        let centerLon = ((lons.min() ?? 0) + (lons.max() ?? 0)) / 2
        let latDelta = max(((lats.max() ?? 0) - (lats.min() ?? 0)) * 2.2, 0.005)
        let lonDelta = max(((lons.max() ?? 0) - (lons.min() ?? 0)) * 2.2, 0.005)
        return .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: centerLat, longitude: centerLon),
            span: MKCoordinateSpan(latitudeDelta: latDelta, longitudeDelta: lonDelta)
        ))
    }

    var body: some View {
        Map(initialPosition: mapPosition, interactionModes: [.pan, .zoom]) {
            ForEach(Array(object.coordinates.enumerated()), id: \.offset) { idx, coord in
                let label: String = {
                    if object.isFormerCoordinate {
                        return "\(object.displayBadge) (Former Site)"
                    }
                    if object.coordinates.count > 1 {
                        return "\(object.displayBadge) • Site \(idx + 1)"
                    }
                    return object.displayBadge
                }()
                Marker(
                    label,
                    systemImage: object.isFormerCoordinate ? "clock.arrow.circlepath" : object.sfSymbol,
                    coordinate: coord.clCoordinate
                )
                .tint(HeritageTheme.objectBadgeColor(for: object))
            }
        }
        .mapControlVisibility(.hidden)
    }
}

// MARK: - Grouped Mission Inn Collection Sheet (for Map Collection Pin)

struct MissionInnObjectsSheetView: View {
    @Environment(LandmarksStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var showMissingOnly = false

    private var displayedObjects: [LandmarkObject] {
        let base = store.matchingMissionInnObjectsForMap
        if showMissingOnly {
            return base.filter { $0.status == .missing }
        }
        return base
    }

    private var missingCount: Int {
        store.matchingMissionInnObjectsForMap.filter { $0.status == .missing }.count
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Image(systemName: "building.columns.fill")
                            .font(.title2)
                            .foregroundStyle(HeritageTheme.objectTeal)
                            .frame(width: 44, height: 44)
                            .background(HeritageTheme.objectTeal.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("Mission Inn Collection")
                                .font(.headline)
                            Text("\(store.matchingMissionInnObjectsForMap.count) designated City Landmark Objects (\(missingCount) location unknown).")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)

                    if let missionInn = store.landmark(withRefNumber: 1) {
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                store.openDetail(for: missionInn)
                            }
                        } label: {
                            Label("Open Mission Inn (Landmark #1)", systemImage: "arrow.up.right.circle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(HeritageTheme.orfOrange)
                        }
                    }

                    if missingCount > 0 {
                        Toggle(isOn: $showMissingOnly) {
                            Label("Show Unknown Location Only (\(missingCount))", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline)
                        }
                        .tint(HeritageTheme.objectMissingAmber)
                    }
                }

                Section("Objects (\(displayedObjects.count))") {
                    ForEach(displayedObjects) { obj in
                        Button {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                store.openDetail(for: obj)
                            }
                        } label: {
                            LandmarkObjectRowView(object: obj, distanceText: nil)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Mission Inn Objects")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                        .foregroundStyle(HeritageTheme.objectTeal)
                }
            }
        }
    }
}
