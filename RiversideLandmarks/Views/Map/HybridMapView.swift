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

final class LandmarkObjectAnnotation: NSObject, MKAnnotation {
    let object: LandmarkObject
    let pointIndex: Int
    let coordinate: CLLocationCoordinate2D
    var annotationKey: String { "\(object.id)#\(pointIndex)" }
    var title: String? { object.displayTitle }
    var subtitle: String? { object.displayBadge }

    init(object: LandmarkObject, pointIndex: Int, coordinate: CLLocationCoordinate2D) {
        self.object = object
        self.pointIndex = pointIndex
        self.coordinate = coordinate
    }
}

final class MissionInnObjectsAnnotation: NSObject, MKAnnotation {
    let coordinate: CLLocationCoordinate2D
    var count: Int
    var title: String? { "Mission Inn Collection" }
    var subtitle: String? { "\(count) City Landmark Objects" }

    init(coordinate: CLLocationCoordinate2D, count: Int) {
        self.coordinate = coordinate
        self.count = count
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

final class LandmarkObjectPinAnnotationView: MKAnnotationView {
    static let reuseID = "LandmarkObjectPinAnnotationView"

    private let badgePill = UIView()
    private let badgeLabel = UILabel()
    private let dashedBorder = CAShapeLayer()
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
        badgePill.layer.cornerRadius = 5
        badgePill.layer.shadowColor = UIColor.black.cgColor
        badgePill.layer.shadowOpacity = 0.28
        badgePill.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        badgePill.layer.shadowRadius = 2.5

        dashedBorder.fillColor = UIColor.clear.cgColor
        dashedBorder.strokeColor = UIColor.white.withAlphaComponent(0.9).cgColor
        dashedBorder.lineWidth = 1.2
        dashedBorder.lineDashPattern = [3, 2]
        badgePill.layer.addSublayer(dashedBorder)

        badgeLabel.textColor = .white
        badgeLabel.textAlignment = .center
        badgeLabel.adjustsFontSizeToFitWidth = true
        badgeLabel.minimumScaleFactor = 0.72

        pinSquare.layer.cornerRadius = 4
        pinSquare.layer.shadowColor = UIColor.black.cgColor
        pinSquare.layer.shadowOpacity = 0.28
        pinSquare.layer.shadowOffset = CGSize(width: 0, height: 1.5)
        pinSquare.layer.shadowRadius = 2.5

        pinGlyphLayer.fillColor = UIColor.clear.cgColor
        pinGlyphLayer.strokeColor = UIColor.white.cgColor
        pinGlyphLayer.lineWidth = 1.6
        pinGlyphLayer.lineCap = .round

        badgePill.addSubview(badgeLabel)
        pinSquare.layer.addSublayer(pinGlyphLayer)
        addSubview(badgePill)
        addSubview(pinSquare)
    }

    func configure(for object: LandmarkObject, isSelected: Bool) {
        let badgeText = object.displayBadge
        let scale: CGFloat = isSelected ? 1.15 : 1.0
        let pillWidth: CGFloat = max(36, CGFloat(badgeText.count) * 7.2 + 12) * scale
        let pillHeight: CGFloat = 18 * scale
        let squareSize: CGFloat = 19 * scale
        let gap: CGFloat = 2
        let totalHeight = pillHeight + gap + squareSize
        let totalWidth = max(pillWidth, squareSize)

        frame = CGRect(x: 0, y: 0, width: totalWidth, height: totalHeight)
        centerOffset = CGPoint(x: 0, y: -totalHeight / 2)

        let bgColor = HeritageTheme.objectPinUIColor(for: object, selected: isSelected)

        badgePill.frame = CGRect(x: (totalWidth - pillWidth) / 2, y: 0, width: pillWidth, height: pillHeight)
        badgePill.backgroundColor = bgColor
        badgePill.layer.shadowPath = UIBezierPath(roundedRect: badgePill.bounds, cornerRadius: 5).cgPath

        if object.isFormerCoordinate || object.status == .delisted {
            dashedBorder.path = UIBezierPath(roundedRect: badgePill.bounds.insetBy(dx: 1, dy: 1), cornerRadius: 4).cgPath
            dashedBorder.isHidden = false
        } else {
            dashedBorder.isHidden = true
        }

        badgeLabel.frame = badgePill.bounds.insetBy(dx: 4, dy: 1)
        badgeLabel.text = badgeText
        badgeLabel.font = UIFont.systemFont(ofSize: 10.5 * scale, weight: .bold)

        pinSquare.frame = CGRect(x: (totalWidth - squareSize) / 2, y: pillHeight + gap, width: squareSize, height: squareSize)
        pinSquare.backgroundColor = bgColor
        pinSquare.layer.shadowPath = UIBezierPath(roundedRect: pinSquare.bounds, cornerRadius: 4).cgPath

        // Draw crisp white map pin glyph (circle head + vertical stem) matching Landmark pins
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
        zPriority = isSelected ? .max : .defaultSelected
    }
}

final class MissionInnCollectionPinAnnotationView: MKAnnotationView {
    static let reuseID = "MissionInnCollectionPinAnnotationView"

    private let pill = UIView()
    private let iconView = UIImageView()
    private let label = UILabel()
    private let pointer = UIView()

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        canShowCallout = false
        setupViews()
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        pill.backgroundColor = HeritageTheme.objectTealUIColor
        pill.layer.cornerRadius = 12
        pill.layer.borderWidth = 2
        pill.layer.borderColor = UIColor.white.cgColor
        pill.layer.shadowColor = UIColor.black.cgColor
        pill.layer.shadowOpacity = 0.3
        pill.layer.shadowOffset = CGSize(width: 0, height: 2)
        pill.layer.shadowRadius = 4

        iconView.image = UIImage(systemName: "mappin")
        iconView.tintColor = .white
        iconView.contentMode = .scaleAspectFit

        label.textColor = .white
        label.font = UIFont.systemFont(ofSize: 11.5, weight: .bold)

        pointer.backgroundColor = HeritageTheme.objectTealUIColor
        pointer.layer.cornerRadius = 2
        pointer.transform = CGAffineTransform(rotationAngle: .pi / 4)

        pill.addSubview(iconView)
        pill.addSubview(label)
        addSubview(pointer)
        addSubview(pill)
    }

    func configure(count: Int) {
        let text = count == 1 ? "1 Object" : "\(count) Objects"
        label.text = text
        let textWidth = (text as NSString).size(withAttributes: [.font: label.font!]).width
        let pillWidth = ceil(textWidth) + 34
        let pillHeight: CGFloat = 26
        let totalHeight = pillHeight + 5

        frame = CGRect(x: 0, y: 0, width: pillWidth, height: totalHeight)
        centerOffset = CGPoint(x: 0, y: -totalHeight / 2)

        pill.frame = CGRect(x: 0, y: 0, width: pillWidth, height: pillHeight)
        pill.layer.shadowPath = UIBezierPath(roundedRect: pill.bounds, cornerRadius: 12).cgPath
        iconView.frame = CGRect(x: 8, y: 6, width: 14, height: 14)
        label.frame = CGRect(x: 25, y: 0, width: pillWidth - 31, height: pillHeight)
        pointer.frame = CGRect(x: pillWidth / 2 - 4, y: pillHeight - 4, width: 8, height: 8)

        displayPriority = .required
        zPriority = .defaultSelected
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
            ? HeritageTheme.yesterdaysRedFocusedUIColor
            : HeritageTheme.yesterdaysRedUIColor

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
            coneLayer.fillColor = HeritageTheme.yesterdaysRedUIColor.withAlphaComponent(isFocused ? 0.40 : 0.26).cgColor
            coneLayer.strokeColor = HeritageTheme.yesterdaysRedFocusedUIColor.withAlphaComponent(0.80).cgColor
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
    let landmarkObjects: [LandmarkObject]
    let selectedObject: LandmarkObject?
    let showMissionInnObjectsGroup: Bool
    let missionInnCoordinate: CLLocationCoordinate2D
    let missionInnObjectsCount: Int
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
    let onSelectObject: (LandmarkObject?) -> Void
    let onSelectMissionInnCollection: () -> Void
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
        mapView.register(LandmarkObjectPinAnnotationView.self, forAnnotationViewWithReuseIdentifier: LandmarkObjectPinAnnotationView.reuseID)
        mapView.register(MissionInnCollectionPinAnnotationView.self, forAnnotationViewWithReuseIdentifier: MissionInnCollectionPinAnnotationView.reuseID)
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

        // 2b. Sync City Landmark Object Annotations & Mission Inn Group Pin
        coordinator.syncLandmarkObjects(on: mapView, objects: landmarkObjects, selectedObjectId: selectedObject?.id)
        coordinator.syncMissionInnObjectsGroup(
            on: mapView,
            show: showMissionInnObjectsGroup,
            coordinate: missionInnCoordinate,
            count: missionInnObjectsCount
        )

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
            let nearestCoords: [CLLocationCoordinate2D] = {
                if !landmarks.isEmpty {
                    return landmarks
                        .sorted {
                            LocationManager.distanceMiles(from: userCoord, to: $0.coordinate)
                                < LocationManager.distanceMiles(from: userCoord, to: $1.coordinate)
                        }
                        .prefix(5)
                        .map(\.coordinate)
                }
                return landmarkObjects
                    .compactMap(\.primaryCoordinate)
                    .sorted {
                        LocationManager.distanceMiles(from: userCoord, to: $0)
                            < LocationManager.distanceMiles(from: userCoord, to: $1)
                    }
                    .prefix(5)
                    .map { $0 }
            }()

            var rect = MKMapRect(origin: MKMapPoint(userCoord), size: MKMapSize(width: 0, height: 0))
            for coord in nearestCoords {
                let pt = MKMapPoint(coord)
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
            fitMap(
                mapView,
                to: landmarks,
                objects: landmarkObjects,
                missionInnCoord: showMissionInnObjectsGroup ? missionInnCoordinate : nil
            )
        }
    }

    private func fitMap(
        _ mapView: MKMapView,
        to landmarks: [Landmark],
        objects: [LandmarkObject],
        missionInnCoord: CLLocationCoordinate2D?
    ) {
        var coords: [CLLocationCoordinate2D] = landmarks.map(\.coordinate)
        for obj in objects {
            coords.append(contentsOf: obj.coordinates.map(\.clCoordinate))
        }
        if let missionInnCoord {
            coords.append(missionInnCoord)
        }
        guard !coords.isEmpty else { return }

        if coords.count == 1, let only = coords.first {
            let region = MKCoordinateRegion(
                center: only,
                span: MKCoordinateSpan(latitudeDelta: 0.010, longitudeDelta: 0.010)
            )
            mapView.setRegion(region, animated: true)
            return
        }

        var rect = MKMapRect.null
        for coord in coords {
            let pt = MKMapPoint(coord)
            rect = rect.union(MKMapRect(origin: pt, size: MKMapSize(width: 0, height: 0)))
        }
        guard !rect.isNull else { return }

        // If all matching pins are tightly clustered (e.g., same block), use a comfortable neighborhood span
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
                edgePadding: UIEdgeInsets(top: 165, left: 48, bottom: 96, right: 48),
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
        private var objectAnnotations: [String: LandmarkObjectAnnotation] = [:]
        private var lastObjectKeySet: Set<String> = []
        private var lastSelectedObjectId: String?
        private var missionInnGroupAnnotation: MissionInnObjectsAnnotation?
        private var lastMissionInnGroupCount: Int?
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

        func syncLandmarkObjects(on mapView: MKMapView, objects: [LandmarkObject], selectedObjectId: String?) {
            var desiredEntries: [(key: String, object: LandmarkObject, idx: Int, coord: CLLocationCoordinate2D)] = []
            for obj in objects {
                for (idx, coord) in obj.coordinates.enumerated() {
                    desiredEntries.append(("\(obj.id)#\(idx)", obj, idx, coord.clCoordinate))
                }
            }
            let newKeys = Set(desiredEntries.map(\.key))
            if newKeys != lastObjectKeySet {
                let toRemove = lastObjectKeySet.subtracting(newKeys).compactMap { objectAnnotations.removeValue(forKey: $0) }
                if !toRemove.isEmpty {
                    mapView.removeAnnotations(toRemove)
                }

                var toAdd: [LandmarkObjectAnnotation] = []
                for entry in desiredEntries where objectAnnotations[entry.key] == nil {
                    let ann = LandmarkObjectAnnotation(object: entry.object, pointIndex: entry.idx, coordinate: entry.coord)
                    objectAnnotations[entry.key] = ann
                    toAdd.append(ann)
                }
                if !toAdd.isEmpty {
                    mapView.addAnnotations(toAdd)
                }
                lastObjectKeySet = newKeys
            }

            if lastSelectedObjectId != selectedObjectId {
                for ann in objectAnnotations.values {
                    if ann.object.id == lastSelectedObjectId || ann.object.id == selectedObjectId,
                       let view = mapView.view(for: ann) as? LandmarkObjectPinAnnotationView {
                        view.configure(for: ann.object, isSelected: ann.object.id == selectedObjectId)
                    }
                }
                lastSelectedObjectId = selectedObjectId
            }
        }

        func syncMissionInnObjectsGroup(
            on mapView: MKMapView,
            show: Bool,
            coordinate: CLLocationCoordinate2D,
            count: Int
        ) {
            if !show || count <= 0 {
                if let existing = missionInnGroupAnnotation {
                    mapView.removeAnnotation(existing)
                    missionInnGroupAnnotation = nil
                    lastMissionInnGroupCount = nil
                }
                return
            }

            if let existing = missionInnGroupAnnotation {
                if lastMissionInnGroupCount != count {
                    existing.count = count
                    lastMissionInnGroupCount = count
                    if let view = mapView.view(for: existing) as? MissionInnCollectionPinAnnotationView {
                        view.configure(count: count)
                    }
                }
            } else {
                let ann = MissionInnObjectsAnnotation(coordinate: coordinate, count: count)
                missionInnGroupAnnotation = ann
                lastMissionInnGroupCount = count
                mapView.addAnnotation(ann)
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

            if let objAnn = annotation as? LandmarkObjectAnnotation {
                let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: LandmarkObjectPinAnnotationView.reuseID,
                    for: objAnn
                ) as! LandmarkObjectPinAnnotationView
                let isSelected = parent.selectedObject?.id == objAnn.object.id
                view.configure(for: objAnn.object, isSelected: isSelected)
                return view
            }

            if let miAnn = annotation as? MissionInnObjectsAnnotation {
                let view = mapView.dequeueReusableAnnotationView(
                    withIdentifier: MissionInnCollectionPinAnnotationView.reuseID,
                    for: miAnn
                ) as! MissionInnCollectionPinAnnotationView
                view.configure(count: miAnn.count)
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
            } else if let objAnn = view.annotation as? LandmarkObjectAnnotation {
                mapView.deselectAnnotation(objAnn, animated: false)
                let obj = objAnn.object
                DispatchQueue.main.async {
                    self.parent.onSelectObject(obj)
                }
            } else if let miAnn = view.annotation as? MissionInnObjectsAnnotation {
                mapView.deselectAnnotation(miAnn, animated: false)
                DispatchQueue.main.async {
                    self.parent.onSelectMissionInnCollection()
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
                renderer.fillColor = HeritageTheme.yesterdaysRedUIColor.withAlphaComponent(0.18)
                renderer.strokeColor = HeritageTheme.yesterdaysRedFocusedUIColor.withAlphaComponent(0.85)
                renderer.lineWidth = 2
                renderer.lineDashPattern = [5, 4]
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }
    }
}
