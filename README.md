# Riverside Landmarks (iOS)

Native SwiftUI iOS companion to the [City of Riverside Historic Landmarks Map](../landmarks-app) web application, built on 100% free and open-source data from **OpenStreetMap**, **Wikidata**, **Wikimedia Commons**, and **Yesterdays.today**.

## Features

- **Hybrid Interactive Map**:
  - Native Apple MapKit (**Standard**, **Hybrid**, **Satellite**) plus an **OpenStreetMap** tile overlay toggle.
  - Color-coded numbered landmark pins (Purple: Architect credited, Terracotta: Historic landmark, Forest Green: Living tree / natural site).
  - Floating landmark preview card and map pin legend.
- **Georeferenced Historical Photos (Yesterdays.today)**:
  - Automatically fetches georeferenced archival photographs and aerial footprints for any landmark with a Wikidata ID.
  - Displays camera position pins with directional field-of-view cones and dashed aerial polygons right on the map.
- **Search, Multi-Filtering & Year Built Timeline**:
  - Instant search across landmark names, numbers, architects/builders/engineers/planners (including aliases), styles, historic districts, addresses, and descriptions.
  - Filter sheet with Year Built presets (`1870–1900`, `1890–1920`, `1900–1930`, `1930–1985`), custom year steppers, **Has Photo Only**, and **Open to Public** toggles.
- **Tag & Value Explorer**:
  - Browse **Creators** (Architects, Planners, Engineers, Builders, Designers), **Architectural Styles**, **Historic Districts**, **Historical Eras**, and **Trees & Nature**.
  - Tap any creator or style to read detailed biographies, traits, Wikidata/Wikipedia links, and all associated Riverside landmarks, or filter the map in one tap.
- **Rich Landmark Detail Sheet**:
  - Modern & historical photo gallery with a pinch-to-zoom full-screen lightbox.
  - National Historic Landmark & on-site historical plaque cards.
  - Public access & visitor info (Tours, ADA accessibility, Restrooms, Official Website).
  - Live Wikipedia REST API summary fallback when a landmark has no custom description.
  - One-tap native Apple Maps directions and links to the Riverside Cultural Heritage Board, Wikipedia, Wikidata, and OpenStreetMap.
- **Geolocation & "Near Me"**:
  - Uses CoreLocation to calculate distances in miles, sort landmarks by proximity, and fit the map around your location and the closest landmarks (with a Downtown Riverside simulation option for Simulator testing).

## Getting Started

1. Open [RiversideLandmarks.xcodeproj](RiversideLandmarks.xcodeproj) in Xcode (iOS 17.0+ SDK).
2. Select an iPhone or iPad Simulator (or your device with your Apple Developer team selected under **Signing & Capabilities**).
3. Press **Run (`⌘R`)**.

> **Note:** If you haven't run Xcode on this Mac yet, accept the Xcode license once (`sudo xcodebuild -license accept`) or launch Xcode.app before building from the command line.

## Syncing Data from `landmarks-app`

Bundled copies of `landmarks.json` (155 landmarks) and `creators.json` (63 creator biographies) live in `RiversideLandmarks/Resources/`. Whenever you update data in `../landmarks-app`, sync it into this repo with:

```bash
./scripts/sync-data.sh
```

Or pass a custom path to the web repository:

```bash
./scripts/sync-data.sh /path/to/landmarks-app
```

## Project Structure

```text
RiversideLandmarks/
├── Models/          # Landmark, Creator, ArchitecturalStyle, HistoricDistrict, YesterdaysPhoto
├── Services/        # DataLoader, LocationManager, WikipediaService, YesterdaysService
├── ViewModels/      # LandmarksStore (@Observable state, filtering, sorting, Explorer aggregations)
├── Views/
│   ├── Map/         # HybridMapView (MKMapView + OSMTileOverlay), LandmarksMapScreen
│   ├── List/        # LandmarkListView
│   ├── Explorer/    # TagExplorerView
│   ├── Filters/     # FilterSheetView, ActiveFiltersBar
│   ├── Detail/      # LandmarkDetailView, PhotoLightboxView, CreatorDetailView, StyleDetailView
│   └── Components/  # CachedAsyncImage (Wikimedia-friendly User-Agent + NSCache)
└── Resources/       # Bundled landmarks.json & creators.json
```

## Data Provenance & Attribution

- **OpenStreetMap**: Data © OpenStreetMap contributors (ODbL).
- **Wikidata**: Structured data licensed under CC0.
- **Wikipedia & Wikimedia Commons**: Media and summaries licensed under CC BY-SA or Public Domain.
- **Yesterdays.today**: Georeferenced historical photographs via the Yesterdays v2 API.
- **City of Riverside Cultural Heritage Board**: Official landmark designations.
