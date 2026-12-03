import SwiftUI
import UIKit

enum HeritageTheme {
    /// Terracotta primary accent (#C85A32) — matches landmarks-app
    static let terracotta = Color(red: 200 / 255, green: 90 / 255, blue: 50 / 255)
    static let terracottaBright = Color(red: 224 / 255, green: 118 / 255, blue: 78 / 255)

    /// Forest green for trees & natural landmarks (#2E7D32)
    static let forest = Color(red: 46 / 255, green: 125 / 255, blue: 50 / 255)

    /// Purple for architect-designed landmarks (#9333EA)
    static let architectPurple = Color(red: 147 / 255, green: 51 / 255, blue: 234 / 255)

    /// Warm amber for designation / historical badges
    static let amberDark = Color(red: 146 / 255, green: 64 / 255, blue: 14 / 255)
    static let amberTint = Color(red: 254 / 255, green: 243 / 255, blue: 199 / 255)

    /// Teal for historic districts
    static let districtTeal = Color(red: 15 / 255, green: 118 / 255, blue: 110 / 255)

    static func pinUIColor(for landmark: Landmark, selected: Bool = false) -> UIColor {
        if selected {
            return UIColor(red: 224 / 255, green: 118 / 255, blue: 78 / 255, alpha: 1)
        }
        if landmark.isNatureLandmark {
            return UIColor(red: 46 / 255, green: 125 / 255, blue: 50 / 255, alpha: 1)
        }
        if landmark.hasArchitect {
            return UIColor(red: 147 / 255, green: 51 / 255, blue: 234 / 255, alpha: 1)
        }
        return UIColor(red: 200 / 255, green: 90 / 255, blue: 50 / 255, alpha: 1)
    }

    static func pinColor(for landmark: Landmark) -> Color {
        if landmark.isNatureLandmark { return forest }
        if landmark.hasArchitect { return architectPurple }
        return terracotta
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

/// Simple flow layout for wrapping chips cleanly on all iPhone/iPad widths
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
