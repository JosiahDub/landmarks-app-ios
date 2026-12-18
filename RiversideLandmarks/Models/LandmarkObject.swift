import Foundation
import CoreLocation

enum LandmarkObjectStatus: String, Codable, Hashable, Sendable, CaseIterable {
    case active
    case missing
    case delisted

    var displayLabel: String {
        switch self {
        case .active: return "Active"
        case .missing: return "Location Unknown"
        case .delisted: return "Delisted"
        }
    }
}

struct ObjectCoordinate: Codable, Hashable, Sendable {
    let lat: Double
    let lon: Double
    let label: String?

    var clCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

struct ObjectLocationPeriod: Codable, Hashable, Sendable, Identifiable {
    var id: String { "\(name)-\(startDate ?? "")-\(endDate ?? "")-\(isUnknown)" }
    let name: String
    let wikidataId: String?
    let startDate: String?
    let endDate: String?
    let isUnknown: Bool

    var formattedPeriod: String? {
        let startYear = startDate.map { String($0.prefix(4)) }
        let endYear = endDate.map { String($0.prefix(4)) }
        switch (startYear, endYear) {
        case let (s?, e?) where !s.isEmpty && !e.isEmpty:
            return "\(s)–\(e)"
        case let (s?, nil) where !s.isEmpty:
            return isUnknown ? "Since \(s)" : "\(s)–present"
        case let (nil, e?) where !e.isEmpty:
            return "Until \(e)"
        default:
            return nil
        }
    }
}

struct LandmarkObject: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let inventoryNumber: String?
    let objectNumber: Int?
    let name: String
    let historicName: String?
    let objectType: String?
    let description: String
    let wikidataDescription: String?
    let year: String?
    let creator: String?
    let designationDate: String?
    let delistedDate: String?
    let status: LandmarkObjectStatus
    let isMissionInnCollection: Bool
    let currentLocationName: String?
    let currentLocationWikidataId: String?
    let formerLocationName: String?
    let missingSince: String?
    let locationHistory: [ObjectLocationPeriod]
    let coordinates: [ObjectCoordinate]
    let isFormerCoordinate: Bool
    let imageUrl: String?
    let wikidataId: String
    let wikidataUrl: String
    let wikipediaUrl: String?

    var displayBadge: String {
        if let inv = inventoryNumber, !inv.isEmpty {
            return inv
        }
        if let num = objectNumber {
            return "CLO\(num)"
        }
        return "CLO"
    }

    var shortNumberText: String {
        if let inv = inventoryNumber, !inv.isEmpty {
            return inv
        }
        return "Unnumbered"
    }

    var displayTitle: String {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedName.isEmpty { return trimmedName }
        return historicName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? id
    }

    var alternateSubtitleName: String? {
        guard let hn = historicName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !hn.isEmpty,
              hn.caseInsensitiveCompare(displayTitle) != .orderedSame else {
            return nil
        }
        return hn
    }

    var primaryCoordinate: CLLocationCoordinate2D? {
        coordinates.first?.clCoordinate
    }

    var isMultiLocation: Bool {
        coordinates.count > 1 || (coordinates.isEmpty && !isMissionInnCollection && status == .active)
    }

    var formattedDesignationDate: String? {
        Self.formatISODate(designationDate)
    }

    var formattedDelistedDate: String? {
        Self.formatISODate(delistedDate)
    }

    var formattedMissingSince: String? {
        Self.formatISODate(missingSince)
    }

    var locationSummary: String {
        switch status {
        case .missing:
            if let former = formerLocationName, !former.isEmpty {
                if let since = formattedMissingSince {
                    return "Location Unknown (formerly at \(former), missing since \(since))"
                }
                return "Location Unknown (formerly at \(former))"
            }
            return "Location Unknown"
        case .delisted:
            if let former = formerLocationName, !former.isEmpty {
                return "Former site: \(former) (Delisted)"
            }
            return "Delisted (Former Riverside Object)"
        case .active:
            if isMissionInnCollection {
                return "Mission Inn"
            }
            if let loc = currentLocationName, !loc.isEmpty {
                return loc
            }
            return "Riverside, CA"
        }
    }

    var sfSymbol: String {
        let combined = "\(objectType ?? "") \(displayTitle)".lowercased()
        if combined.contains("fountain") { return "drop.fill" }
        if combined.contains("clock") { return "clock.fill" }
        if combined.contains("light") || combined.contains("lamp") { return "lamp.floor.fill" }
        if combined.contains("bell") || combined.contains("carillon") { return "bell.fill" }
        if combined.contains("painting") || combined.contains("alps") || combined.contains("san juan") || combined.contains("vows") { return "paintpalette.fill" }
        if combined.contains("window") || combined.contains("stained") { return "window.ceiling" }
        if combined.contains("altar") { return "sparkles" }
        if combined.contains("chair") { return "chair.lounge.fill" }
        if combined.contains("organ") { return "music.note" }
        if combined.contains("flyer") || combined.contains("aviation") { return "airplane" }
        if combined.contains("carousel") { return "figure.equestrian.sports" }
        if combined.contains("pergola") || combined.contains("arch") { return "beach.umbrella.fill" }
        if combined.contains("curb") || combined.contains("gutter") { return "road.lanes" }
        if combined.contains("door") { return "door.left.hand.closed" }
        if combined.contains("buddha") || combined.contains("statue") || combined.contains("dragon") || combined.contains("pagoda") { return "building.columns.fill" }
        if combined.contains("hitching") { return "link" }
        if combined.contains("stone") || combined.contains("mill") { return "circle.hexagongrid.fill" }
        return "star.circle.fill"
    }

    func applying(sheetOverride: SheetObjectOverride) -> LandmarkObject {
        let mergedStatus: LandmarkObjectStatus
        if status == .delisted {
            mergedStatus = .delisted
        } else if sheetOverride.status?.lowercased() == "missing" {
            mergedStatus = .missing
        } else {
            mergedStatus = status
        }

        let mergedLocationName: String?
        if mergedStatus == .missing {
            mergedLocationName = "Location Unknown"
        } else if mergedStatus == .delisted {
            mergedLocationName = currentLocationName
        } else {
            mergedLocationName = currentLocationName ?? sheetOverride.location
        }

        return LandmarkObject(
            id: id,
            inventoryNumber: inventoryNumber,
            objectNumber: objectNumber,
            name: name,
            historicName: sheetOverride.historicName ?? historicName,
            objectType: sheetOverride.objectType ?? objectType,
            description: sheetOverride.description ?? description,
            wikidataDescription: wikidataDescription,
            year: sheetOverride.year ?? year,
            creator: sheetOverride.creator ?? creator,
            designationDate: designationDate,
            delistedDate: delistedDate,
            status: mergedStatus,
            isMissionInnCollection: isMissionInnCollection,
            currentLocationName: mergedLocationName,
            currentLocationWikidataId: currentLocationWikidataId,
            formerLocationName: formerLocationName,
            missingSince: missingSince,
            locationHistory: locationHistory,
            coordinates: coordinates,
            isFormerCoordinate: isFormerCoordinate,
            imageUrl: imageUrl,
            wikidataId: wikidataId,
            wikidataUrl: wikidataUrl,
            wikipediaUrl: wikipediaUrl
        )
    }

    private static func formatISODate(_ raw: String?) -> String? {
        guard let raw, !raw.isEmpty else { return nil }
        let parts = raw.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return raw
        }
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        guard let date = Calendar(identifier: .gregorian).date(from: comps) else { return raw }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: date)
    }
}

enum LandmarkObjectFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case outdoor = "Outdoor"
    case missionInn = "Mission Inn"
    case missing = "Missing"
    case delisted = "Delisted"

    var id: String { rawValue }
}

enum MapContentFilter: String, CaseIterable, Identifiable {
    case both = "Landmarks & Objects"
    case landmarksOnly = "Landmarks Only"
    case objectsOnly = "Objects Only"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .both: return "All"
        case .landmarksOnly: return "Landmarks"
        case .objectsOnly: return "Objects"
        }
    }

    var systemImage: String {
        switch self {
        case .both: return "square.stack.3d.up.fill"
        case .landmarksOnly: return "building.columns.fill"
        case .objectsOnly: return "sparkles"
        }
    }
}
