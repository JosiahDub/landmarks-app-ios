import SwiftUI
import UIKit

enum HeritageTheme {
    /// Official ORF Figma primary orange (#DD6910)
    static let orfOrange = Color(red: 221 / 255, green: 105 / 255, blue: 16 / 255)
    static let orfOrangeUIColor = UIColor(red: 221 / 255, green: 105 / 255, blue: 16 / 255, alpha: 1)

    /// ORF Events Calendar brand orange (#CE6F2E)
    static let orfCalendarOrange = Color(red: 206 / 255, green: 111 / 255, blue: 46 / 255)

    /// Charcoal ink for selected map pins & visited badge (#231F20)
    static let orfInk = Color(red: 35 / 255, green: 31 / 255, blue: 32 / 255)
    static let orfInkUIColor = UIColor(red: 35 / 255, green: 31 / 255, blue: 32 / 255, alpha: 1)

    /// Warm parchment/sand bar (#E2DDCE light, warm dark charcoal in dark mode)
    static let orfParchment = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 46 / 255, green: 42 / 255, blue: 36 / 255, alpha: 1)
            : UIColor(red: 226 / 255, green: 221 / 255, blue: 206 / 255, alpha: 1)
    })

    /// Light neutral footer background (#EEEEEE light, secondarySystemBackground dark)
    static let orfFooterBackground = Color(UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.secondarySystemBackground
            : UIColor(red: 238 / 255, green: 238 / 255, blue: 238 / 255, alpha: 1)
    })

    /// Explore By section palette from Figma
    static let exploreHeaderBrown = Color(red: 93 / 255, green: 52 / 255, blue: 21 / 255)   // #5D3415
    static let exploreArchitect = Color(red: 186 / 255, green: 111 / 255, blue: 53 / 255)   // #BA6F35
    static let exploreStyle = Color(red: 141 / 255, green: 63 / 255, blue: 3 / 255)         // #8D3F03
    static let exploreEra = Color(red: 240 / 255, green: 156 / 255, blue: 29 / 255)         // #F09C1D
    static let goldHighlight = Color(red: 240 / 255, green: 156 / 255, blue: 29 / 255)      // #F09C1D

    // Semantic aliases used across views
    static let terracotta = orfOrange
    static let terracottaBright = Color(red: 235 / 255, green: 126 / 255, blue: 42 / 255)
    static let forest = Color(red: 46 / 255, green: 125 / 255, blue: 50 / 255)
    static let architectPurple = exploreArchitect
    static let amberDark = exploreStyle
    static let amberTint = orfParchment
    static let districtTeal = Color(red: 15 / 255, green: 118 / 255, blue: 110 / 255)
    /// City Landmark Objects color (#E49F3F per designer spec)
    static let objectGold = Color(red: 228 / 255, green: 159 / 255, blue: 63 / 255)
    static let objectGoldUIColor = UIColor(red: 228 / 255, green: 159 / 255, blue: 63 / 255, alpha: 1)
    static let objectTeal = objectGold
    static let objectTealUIColor = objectGoldUIColor
    static let objectDelistedGray = Color(red: 100 / 255, green: 116 / 255, blue: 139 / 255)
    static let objectDelistedGrayUIColor = UIColor(red: 100 / 255, green: 116 / 255, blue: 139 / 255, alpha: 1)
    static let objectMissingAmber = Color(red: 180 / 255, green: 83 / 255, blue: 9 / 255)

    /// Yesterdays.today historical camera pin & overlay dark red (#991B1B / #7F1D1D focused)
    static let yesterdaysRed = Color(red: 153 / 255, green: 27 / 255, blue: 27 / 255)
    static let yesterdaysRedUIColor = UIColor(red: 153 / 255, green: 27 / 255, blue: 27 / 255, alpha: 1)
    static let yesterdaysRedFocusedUIColor = UIColor(red: 127 / 255, green: 29 / 255, blue: 29 / 255, alpha: 1)

    static func pinUIColor(for landmark: Landmark, selected: Bool = false) -> UIColor {
        selected ? orfInkUIColor : orfOrangeUIColor
    }

    static func pinColor(for landmark: Landmark) -> Color {
        orfOrange
    }

    static func objectPinUIColor(for object: LandmarkObject, selected: Bool = false) -> UIColor {
        if selected { return orfInkUIColor }
        if object.status == .delisted { return objectDelistedGrayUIColor }
        return objectTealUIColor
    }

    static func objectBadgeColor(for object: LandmarkObject) -> Color {
        switch object.status {
        case .active: return objectTeal
        case .missing: return objectMissingAmber
        case .delisted: return objectDelistedGray
        }
    }
}

struct BadgePill: View {
    let text: String
    var systemImage: String? = nil
    var foreground: Color = HeritageTheme.amberDark
    var background: Color = HeritageTheme.amberTint

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.caption2.weight(.semibold))
            }
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(foreground)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(background, in: Capsule())
    }
}

/// Flow layout for wrapping chips cleanly on all iPhone/iPad widths
struct WrappingHStack: Layout {
    var horizontalSpacing: CGFloat = 8
    var verticalSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var currentX: CGFloat = 0
        var currentY: CGFloat = 0
        var rowHeight: CGFloat = 0
        var totalWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth && currentX > 0 {
                currentX = 0
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            rowHeight = max(rowHeight, size.height)
            currentX += size.width + horizontalSpacing
            totalWidth = max(totalWidth, currentX - horizontalSpacing)
        }

        return CGSize(width: min(totalWidth, maxWidth), height: currentY + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var currentX = bounds.minX
        var currentY = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > bounds.maxX && currentX > bounds.minX {
                currentX = bounds.minX
                currentY += rowHeight + verticalSpacing
                rowHeight = 0
            }
            subview.place(
                at: CGPoint(x: currentX, y: currentY),
                proposal: ProposedViewSize(width: size.width, height: size.height)
            )
            rowHeight = max(rowHeight, size.height)
            currentX += size.width + horizontalSpacing
        }
    }
}
