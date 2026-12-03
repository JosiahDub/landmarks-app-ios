import SwiftUI
import MapKit

// MARK: - OpenStreetMap Tile Overlay

final class OSMTileOverlay: MKTileOverlay {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.urlCache = URLCache(memoryCapacity: 25 * 1024 * 1024, diskCapacity: 100 * 1024 * 1024)
        config.httpAdditionalHeaders = [
            "User-Agent": "RiversideLandmarks-iOS/1.0 (https://riversideca.gov; historic landmarks map)"
        ]
        self.session = URLSession(configuration: config)
        super.init(urlTemplate: "https://tile.openstreetmap.org/{z}/{x}/{y}.png")
        self.canReplaceMapContent = true
        self.maximumZ = 19
        self.minimumZ = 1
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, Error?) -> Void) {
        let url = self.url(forTilePath: path)
        var request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad, timeoutInterval: 15)
        request.setValue("RiversideLandmarks-iOS/1.0 (https://riversideca.gov)", forHTTPHeaderField: "User-Agent")
        session.dataTask(with: request) { data, _, error in
            result(data, error)
        }.resume()
    }
}

// MARK: - Map Annotations

final class LandmarkAnnotation: NSObject, MKAnnotation {
    let landmark: Landmark
    var coordinate: CLLocationCoordinate2D { landmark.coordinate }
    var title: String? { landmark.name }
    var subtitle: String? { "Landmark #\(landmark.displayRef)" }

    init(landmark: Landmark) {
        self.landmark = landmark
    }
}

final class YesterdaysPhotoAnnotation: NSObject, MKAnnotation {
    let photo: YesterdaysPhoto
    var coordinate: CLLocationCoordinate2D { photo.coordinate }
    var title: String? { photo.title }
    var subtitle: String? { photo.dateDisplay ?? photo.compassLabel }

    init(photo: YesterdaysPhoto) {
        self.photo = photo
    }
}

final class SimulatedUserAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    var title: String? { "Downtown Riverside (Simulated)" }

    init(coordinate: CLLocationCoordinate2D) {
        self.coordinate = coordinate
    }
}

// MARK: - Custom Annotation Views

final class LandmarkPinAnnotationView: MKAnnotationView {
    static let reuseID = "LandmarkPinAnnotationView"

    private let numberPill = UIView()
    private let numberLabel = UILabel()
    private let pinSquare = UIView()
    private let pinGlyphLayer = CAShapeLayer()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        canShowCallout = false
        setupViews()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        numberPill.layer.cornerRadius = 5
        numberPill.layer.shadowColor = UIColor.black.cgColor
        numberPill.layer.shadowOpacity = 0.28
        numberPill.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        numberPill.layer.shadowRadius = 2.5

        numberLabel.textColor = .white
        numberLabel.textAlignment = .center
        numberLabel.adjustsFontSizeToFitWidth = true
        numberLabel.minimumScaleFactor = 0.75

        pinSquare.layer.cornerRadius = 4
        pinSquare.layer.shadowColor = UIColor.black.cgColor
        pinSquare.layer.shadowOpacity = 0.28
        pinSquare.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        pinSquare.layer.shadowRadius = 2.5

        pinGlyphLayer.fillColor = UIColor.clear.cgColor
        pinGlyphLayer.strokeColor = UIColor.white.cgColor
        pinGlyphLayer.lineWidth = 1.6
        pinGlyphLayer.lineCap = .round

        numberPill.addSubview(numberLabel)
        pinSquare.layer.addSublayer(pinGlyphLayer)
        addSubview(numberPill)
        addSubview(pinSquare)
    }

    func configure(for landmark: Landmark, isSelected: Bool) {
        let refText = landmark.displayRef.isEmpty ? "★" : landmark.displayRef
        let scale: CGFloat = isSelected ? 1.15 : 1.0
        let pillWidth: CGFloat = (refText.count >= 3 ? 34 : 28) * scale
        let pillHeight: CGFloat = 18 * scale
        let squareSize: CGFloat = 19 * scale
        let gap: CGFloat = 2
        let totalHeight = pillHeight + gap + squareSize
        let totalWidth = max(pillWidth, squareSize)

        frame = CGRect(x: 0, y: 0, width: totalWidth, height: totalHeight)
        centerOffset = CGPoint(x: 0, y: -totalHeight / 2)

        let bgColor = HeritageTheme.pinUIColor(for: landmark, selected: isSelected)

        numberPill.frame = CGRect(x: (totalWidth - pillWidth) / 2, y: 0, width: pillWidth, height: pillHeight)
        numberPill.backgroundColor = bgColor
        numberPill.layer.shadowPath = UIBezierPath(roundedRect: numberPill.bounds, cornerRadius: 5).cgPath

        numberLabel.frame = numberPill.bounds.insetBy(dx: 3, dy: 1)
        numberLabel.text = refText
        numberLabel.font = UIFont.systemFont(ofSize: 11.5 * scale, weight: .bold)

        pinSquare.frame = CGRect(x: (totalWidth - squareSize) / 2, y: pillHeight + gap, width: squareSize, height: squareSize)
        pinSquare.backgroundColor = bgColor
        pinSquare.layer.shadowPath = UIBezierPath(roundedRect: pinSquare.bounds, cornerRadius: 4).cgPath

        // Draw crisp white pin glyph (circle head + vertical stem) matching the ORF Figma map pins
        let cx = squareSize / 2
        let headRadius: CGFloat = 2.6 * scale
        let headCenterY: CGFloat = 6.2 * scale
        let path = UIBezierPath()
        path.addArc(
            withCenter: CGPoint(x: cx, y: headCenterY),
            radius: headRadius,
            startAngle: 0,
            endAngle: .pi * 2,
            clockwise: true
        )
        path.move(to: CGPoint(x: cx, y: headCenterY + headRadius))
        path.addLine(to: CGPoint(x: cx, y: squareSize - 4.0 * scale))
        pinGlyphLayer.path = path.cgPath
        pinGlyphLayer.lineWidth = 1.6 * scale

        displayPriority = .required
        zPriority = isSelected ? .max : .defaultUnselected
    }
}

final class YesterdaysPhotoAnnotationView: MKAnnotationView {
    static let reuseID = "YesterdaysPhotoAnnotationView"

    private let coneLayer = CAShapeLayer()
    private let badgeView = UIView()
    private let iconView = UIImageView()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        canShowCallout = false
        setupViews()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        frame = CGRect(x: 0, y: 0, width: 64, height: 64)
        layer.addSublayer(coneLayer)

        badgeView.layer.borderColor = UIColor.white.cgColor
        badgeView.layer.borderWidth = 2
        badgeView.layer.shadowColor = UIColor.black.cgColor
        badgeView.layer.shadowOpacity = 0.35
        badgeView.layer.shadowOffset = CGSize(width: 0, height: 2)
        badgeView.layer.shadowRadius = 4

        iconView.image = UIImage(systemName: "camera.fill")
        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit

        badgeView.addSubview(iconView)
        addSubview(badgeView)
    }

    func configure(for photo: YesterdaysPhoto, isFocused: Bool) {
        let size: CGFloat = isFocused ? 32 : 26
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        badgeView.frame = CGRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size)
        badgeView.layer.cornerRadius = size / 2
        badgeView.layer.shadowPath = UIBezierPath(ovalIn: badgeView.bounds).cgPath
        badgeView.backgroundColor = isFocused
            ? UIColor(red: 180 / 255, green: 83 / 255, blue: 9 / 255, alpha: 1)
            : UIColor(red: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 1)

        iconView.frame = badgeView.bounds.insetBy(dx: 6, dy: 6)

        // Draw camera field-of-view direction wedge if bearing is available
        if let direction = photo.direction {
            let radius: CGFloat = isFocused ? 30 : 24
            let halfAngle: CGFloat = 25 * .pi / 180
            // 0° = North (-pi/2 in UIKit coordinates)
            let centerAngle = CGFloat(direction) * .pi / 180 - (.pi / 2)
            let path = UIBezierPath()
            path.move(to: center)
            path.addArc(withCenter: center, radius: radius, startAngle: centerAngle - halfAngle, endAngle: centerAngle + halfAngle, clockwise: true)
            path.close()
            coneLayer.path = path.cgPath
            coneLayer.fillColor = UIColor(red: 245 / 255, green: 158 / 255, blue: 11 / 255, alpha: isFocused ? 0.45 : 0.30).cgColor
            coneLayer.strokeColor = UIColor(red: 180 / 255, green: 83 / 255, blue: 9 / 255, alpha: 0.75).cgColor
            coneLayer.lineWidth = 1.2
            coneLayer.isHidden = false
        } else {
            coneLayer.isHidden = true
        }

        displayPriority = .required
        zPriority = isFocused ? .max : .defaultSelected
    }
}

// MARK: - Hybrid Map View (Apple MapKit + OpenStreetMap Tile Overlay)

struct HybridMapView: UIViewRepresentable {
    let landmarks: [Landmark]
    let selectedLandmark: Landmark?
    let mapLayer: MapLayerStyle
    let userCoordinate: CLLocationCoordinate2D?
    let isSimulatedLocation: Bool
    let yesterdaysPhotos: [YesterdaysPhoto]
    let yesterdaysAerials: [YesterdaysAerialPolygon]
    let showHistoricalPhotos: Bool
    let focusedPhotoId: Int?
    let nearMeTrigger: UUID?
    let fitFilteredTrigger: UUID?
    let focusTrigger: (id: UUID, coordinate: CLLocationCoordinate2D, spanDelta: Double)?
    let onSelectLandmark: (Landmark?) -> Void
    let onSelectHistoricalPhoto: (YesterdaysPhoto) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let mapView = MKMapView()
        mapView.delegate = context.coordinator
        mapView.showsCompass = true
        mapView.showsScale = true
        mapView.showsUserLocation = true
        mapView.register(LandmarkPinAnnotationView.self, forAnnotationViewWithReuseIdentifier: LandmarkPinAnnotationView.reuseID)
        mapView.register(YesterdaysPhotoAnnotationView.self, forAnnotationViewWithReuseIdentifier: YesterdaysPhotoAnnotationView.reuseID)

        let initialRegion = MKCoordinateRegion(
            center: LocationManager.defaultMapCenter,
            span: MKCoordinateSpan(latitudeDelta: 0.065, longitudeDelta: 0.065)
        )
        mapView.setRegion(initialRegion, animated: false)
        return mapView
    }

    func updateUIView(_ mapView: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self

        // 1. Update Map Layer (Standard / Hybrid / Satellite / OpenStreetMap)
        coordinator.updateMapLayer(on: mapView, to: mapLayer)

        // 2. Sync Landmark Annotations
        coordinator.syncLandmarks(on: mapView, landmarks: landmarks, selectedId: selectedLandmark?.id)

        // 3. Sync Simulated User Pin
        coordinator.syncSimulatedUser(on: mapView, coordinate: isSimulatedLocation ? userCoordinate : nil)

        // 4. Sync Yesterdays Historical Photo Pins & Aerial Polygons
        coordinator.syncHistoricalOverlays(
            on: mapView,
            photos: showHistoricalPhotos ? yesterdaysPhotos : [],
            aerials: showHistoricalPhotos ? yesterdaysAerials : [],
            focusedPhotoId: focusedPhotoId
        )

        // 5. Handle one-shot Focus Trigger
        if let trigger = focusTrigger, coordinator.lastFocusTriggerId != trigger.id {
            coordinator.lastFocusTriggerId = trigger.id
            let region = MKCoordinateRegion(
                center: trigger.coordinate,
                span: MKCoordinateSpan(latitudeDelta: trigger.spanDelta, longitudeDelta: trigger.spanDelta)
            )
            mapView.setRegion(region, animated: true)
        }

        // 6. Handle one-shot Near Me Trigger (zoom to fit user + closest landmarks)
        if let trigger = nearMeTrigger, coordinator.lastNearMeTriggerId != trigger, let userCoord = userCoordinate {
            coordinator.lastNearMeTriggerId = trigger
            let nearest = landmarks
                .sorted {
                    LocationManager.distanceMiles(from: userCoord, to: $0.coordinate)
                        < LocationManager.distanceMiles(from: userCoord, to: $1.coordinate)
                }
                .prefix(5)

            var rect = MKMapRect(origin: MKMapPoint(userCoord), size: MKMapSize(width: 0, height: 0))
            for lm in nearest {
                let pt = MKMapPoint(lm.coordinate)
                rect = rect.union(MKMapRect(origin: pt, size: MKMapSize(width: 0, height: 0)))
            }
            if rect.isEmpty || rect.size.width < 800 {
                let region = MKCoordinateRegion(
                    center: userCoord,
                    span: MKCoordinateSpan(latitudeDelta: 0.015, longitudeDelta: 0.015)
                )
                mapView.setRegion(region, animated: true)
            } else {
                mapView.setVisibleMapRect(
                    rect,
                    edgePadding: UIEdgeInsets(top: 120, left: 50, bottom: 180, right: 50),
                    animated: true
                )
            }
        }

        // 7. Handle one-shot Fit Filtered Results Trigger
        if let trigger = fitFilteredTrigger, coordinator.lastFitFilteredTriggerId != trigger {
            coordinator.lastFitFilteredTriggerId = trigger
            fitMap(mapView, to: landmarks)
        }
    }

    private func fitMap(_ mapView: MKMapView, to landmarks: [Landmark]) {
        guard !landmarks.isEmpty else { return }

        if landmarks.count == 1, let only = landmarks.first {
            let region = MKCoordinateRegion(
                center: only.coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.010, longitudeDelta: 0.010)
            )
            mapView.setRegion(region, animated: true)
            return
        }

        var rect = MKMapRect.null
        for lm in landmarks {
            let pt = MKMapPoint(lm.coordinate)
            rect = rect.union(MKMapRect(origin: pt, size: MKMapSize(width: 0, height: 0)))
        }
        guard !rect.isNull else { return }

        // If all matching landmarks are tightly clustered (e.g., same block), use a comfortable neighborhood span
        if rect.size.width < 1200 && rect.size.height < 1200 {
            let center = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
            let region = MKCoordinateRegion(
                center: center,
                span: MKCoordinateSpan(latitudeDelta: 0.010, longitudeDelta: 0.010)
            )
            mapView.setRegion(region, animated: true)
        } else {
            mapView.setVisibleMapRect(
                rect,
                edgePadding: UIEdgeInsets(top: 150, left: 48, bottom: 96, right: 48),
                animated: true
            )
        }
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: HybridMapView
        private var currentLayer: MapLayerStyle?
        private var osmOverlay: OSMTileOverlay?
        private var landmarkAnnotations: [String: LandmarkAnnotation] = [:]
        private var lastLandmarkIdSet: Set<String> = []
        private var lastSelectedLandmarkId: String?
        private var photoAnnotations: [Int: YesterdaysPhotoAnnotation] = [:]
        private var lastFocusedPhotoId: Int?
        private var aerialOverlays: [MKPolygon] = []
        private var lastAerialIds: [Int] = []
        private var simulatedUserAnnotation: SimulatedUserAnnotation?

        var lastNearMeTriggerId: UUID?
        var lastFitFilteredTriggerId: UUID?
        var lastFocusTriggerId: UUID?

        init(parent: HybridMapView) {
            self.parent = parent
        }

        func updateMapLayer(on mapView: MKMapView, to layer: MapLayerStyle) {
            guard currentLayer != layer else { return }
            currentLayer = layer

            if let existing = osmOverlay {
                mapView.removeOverlay(existing)
                osmOverlay = nil
            }

            switch layer {
            case .standard:
                mapView.preferredConfiguration = MKStandardMapConfiguration(elevationStyle: .flat)
            case .hybrid:
                mapView.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: .flat)
            case .satellite:
                mapView.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: .flat)
            case .osm:
                mapView.preferredConfiguration = MKStandardMapConfiguration(elevationStyle: .flat)
                let overlay = OSMTileOverlay()
                osmOverlay = overlay
                mapView.addOverlay(overlay, level: .aboveLabels)
            }
        }

        func syncLandmarks(on mapView: MKMapView, landmarks: [Landmark], selectedId: String?) {
            let newIds = Set(landmarks.map(\.id))
            if newIds != lastLandmarkIdSet {
                let toRemove = lastLandmarkIdSet.subtracting(newIds).compactMap { landmarkAnnotations.removeValue(forKey: $0) }
                if !toRemove.isEmpty {
                    mapView.removeAnnotations(toRemove)
                }

                var toAdd: [LandmarkAnnotation] = []
                for lm in landmarks where landmarkAnnotations[lm.id] == nil {
                    let ann = LandmarkAnnotation(landmark: lm)
                    landmarkAnnotations[lm.id] = ann
                    toAdd.append(ann)
                }
                if !toAdd.isEmpty {
                    mapView.addAnnotations(toAdd)
                }
                lastLandmarkIdSet = newIds
            }

            // Refresh styling on previously/newly selected pins
            if lastSelectedLandmarkId != selectedId {
                if let prev = lastSelectedLandmarkId, let ann = landmarkAnnotations[prev],
                   let view = mapView.view(for: ann) as? LandmarkPinAnnotationView {
                    view.configure(for: ann.landmark, isSelected: false)
                }
                if let next = selectedId, let ann = landmarkAnnotations[next],
                   let view = mapView.view(for: ann) as? LandmarkPinAnnotationView {
                    view.configure(for: ann.landmark, isSelected: true)
                }
                lastSelectedLandmarkId = selectedId
            }
        }

        func syncSimulatedUser(on mapView: MKMapView, coordinate: CLLocationCoordinate2D?) {
            if let existing = simulatedUserAnnotation {
                if let coordinate,
                   existing.coordinate.latitude == coordinate.latitude,
                   existing.coordinate.longitude == coordinate.longitude {
                    return
                }
                mapView.removeAnnotation(existing)
                simulatedUserAnnotation = nil
            }
            if let coordinate {
                let ann = SimulatedUserAnnotation(coordinate: coordinate)
                simulatedUserAnnotation = ann
                mapView.addAnnotation(ann)
            }
        }

        func syncHistoricalOverlays(
            on mapView: MKMapView,
            photos: [YesterdaysPhoto],
            aerials: [YesterdaysAerialPolygon],
            focusedPhotoId: Int?
        ) {
            let newPhotoIds = Set(photos.map(\.id))
            let oldPhotoIds = Set(photoAnnotations.keys)

            let removedPhotos = oldPhotoIds.subtracting(newPhotoIds).compactMap { photoAnnotations.removeValue(forKey: $0) }
            if !removedPhotos.isEmpty {
                mapView.removeAnnotations(removedPhotos)
            }

            var addedPhotos: [YesterdaysPhotoAnnotation] = []
            for photo in photos where photoAnnotations[photo.id] == nil {
                let ann = YesterdaysPhotoAnnotation(photo: photo)
                photoAnnotations[photo.id] = ann
                addedPhotos.append(ann)
            }
            if !addedPhotos.isEmpty {
                mapView.addAnnotations(addedPhotos)
            }

            if lastFocusedPhotoId != focusedPhotoId {
                if let prev = lastFocusedPhotoId, let ann = photoAnnotations[prev],
                   let view = mapView.view(for: ann) as? YesterdaysPhotoAnnotationView {
                    view.configure(for: ann.photo, isFocused: false)
                }
                if let next = focusedPhotoId, let ann = photoAnnotations[next],
                   let view = mapView.view(for: ann) as? YesterdaysPhotoAnnotationView {
                    view.configure(for: ann.photo, isFocused: true)
                }
                lastFocusedPhotoId = focusedPhotoId
            }

            // Aerial Polygons
            let newAerialIds = aerials.map(\.id)
            if newAerialIds != lastAerialIds {
                if !aerialOverlays.isEmpty {
                    mapView.removeOverlays(aerialOverlays)
                    aerialOverlays = []
                }
                let polygons: [MKPolygon] = aerials.compactMap { aerial in
                    let coords = aerial.outerRingCoordinates
                    guard coords.count >= 3 else { return nil }
                    let poly = MKPolygon(coordinates: coords, count: coords.count)
                    poly.title = aerial.title
                    return poly
                }
                aerialOverlays = polygons
                lastAerialIds = newAerialIds
                if !polygons.isEmpty {
                    mapView.addOverlays(polygons, level: .aboveRoads)
                }
            }
        }

        // MARK: - MKMapViewDelegate

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation {
                return nil
            }

            if let lmAnn = annotation as? LandmarkAnnotation {
                let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: LandmarkPinAnnotationView.reuseID,
                    for: lmAnn
                ) as! LandmarkPinAnnotationView
                let isSelected = parent.selectedLandmark?.id == lmAnn.landmark.id
                view.configure(for: lmAnn.landmark, isSelected: isSelected)
                return view
            }

            if let photoAnn = annotation as? YesterdaysPhotoAnnotation {
                let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: YesterdaysPhotoAnnotationView.reuseID,
                    for: photoAnn
                ) as! YesterdaysPhotoAnnotationView
                view.configure(for: photoAnn.photo, isFocused: parent.focusedPhotoId == photoAnn.photo.id)
                return view
            }

            if annotation is SimulatedUserAnnotation {
                let id = "SimulatedUser"
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: id)
                    ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
                view.annotation = annotation
                let dot = UIView(frame: CGRect(x: 0, y: 0, width: 20, height: 20))
                dot.backgroundColor = .systemBlue
                dot.layer.cornerRadius = 10
                dot.layer.borderWidth = 3
                dot.layer.borderColor = UIColor.white.cgColor
                dot.layer.shadowColor = UIColor.systemBlue.cgColor
                dot.layer.shadowOpacity = 0.5
                dot.layer.shadowRadius = 6
                view.subviews.forEach { $0.removeFromSuperview() }
                view.frame = dot.bounds
                view.addSubview(dot)
                view.canShowCallout = true
                return view
            }

            return nil
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            if let lmAnn = view.annotation as? LandmarkAnnotation {
                mapView.deselectAnnotation(lmAnn, animated: false)
                let landmark = lmAnn.landmark
                DispatchQueue.main.async {
                    self.parent.onSelectLandmark(landmark)
                }
            } else if let photoAnn = view.annotation as? YesterdaysPhotoAnnotation {
                mapView.deselectAnnotation(photoAnn, animated: false)
                let photo = photoAnn.photo
                DispatchQueue.main.async {
                    self.parent.onSelectHistoricalPhoto(photo)
                }
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tileOverlay = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tileOverlay)
            }
            if let polygon = overlay as? MKPolygon {
                let renderer = MKPolygonRenderer(polygon: polygon)
                renderer.fillColor = UIColor(red: 245 / 255, green: 158 / 255, blue: 11 / 255, alpha: 0.22)
                renderer.strokeColor = UIColor(red: 180 / 255, green: 83 / 255, blue: 9 / 255, alpha: 0.85)
                renderer.lineWidth = 2
                renderer.lineDashPattern = [5, 4]
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
