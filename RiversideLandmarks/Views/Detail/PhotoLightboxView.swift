import SwiftUI

struct PhotoLightboxView: View {
    let items: [GalleryItem]
    @State var currentIndex: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                TabView(selection: $currentIndex) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ZoomableRemoteImage(url: item.imageURL)
                            .tag(index)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: items.count > 1 ? .automatic : .never))

                // Bottom Caption Bar
                if items.indices.contains(currentIndex) {
                    let current = items[currentIndex]
                    VStack {
                        Spacer()
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 8) {
                                Text(current.kind.rawValue)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(HeritageTheme.amberTint, in: Capsule())

                                if let date = current.pointInTime, !date.isEmpty {
                                    Text(date)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white.opacity(0.9))
                                }

                                Spacer()

                                Text("\(currentIndex + 1) / \(items.count)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.75))
                            }

                            Text(current.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .lineLimit(2)

                            if let subtitle = current.subtitle, !subtitle.isEmpty {
                                Text(subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.75))
                                    .lineLimit(2)
                            }

                            HStack(spacing: 14) {
                                if let commonsURL = current.commonsURL {
                                    Link(destination: commonsURL) {
                                        Label("Wikimedia Commons", systemImage: "arrow.up.right.square")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(HeritageTheme.terracottaBright)
                                    }
                                }
                                if let externalURL = current.externalURL {
                                    Link(destination: externalURL) {
                                        Label("Source Page", systemImage: "safari")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white.opacity(0.9))
                                    }
                                }
                            }
                            .padding(.top, 2)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LinearGradient(
                                colors: [.clear, .black.opacity(0.85)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                    }
                    .ignoresSafeArea(edges: .bottom)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.title2)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(.white)
                    }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
    }
}

private struct ZoomableRemoteImage: View {
    let url: URL?
    @State private var scale: CGFloat = 1.0
    @State private var lastScale: CGFloat = 1.0

    var body: some View {
        CachedRemoteImage(url: url, contentMode: .fit) {
            VStack(spacing: 12) {
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .scaleEffect(scale)
        .gesture(
            MagnificationGesture()
                .onChanged { value in
                    scale = max(1.0, min(lastScale * value, 4.0))
                }
                .onEnded { _ in
                    lastScale = scale
                }
        )
        .onTapGesture(count: 2) {
            withAnimation(.spring(response: 0.3)) {
                if scale > 1.0 {
                    scale = 1.0
                    lastScale = 1.0
                } else {
                    scale = 2.5
                    lastScale = 2.5
                }
            }
        }
        .padding(.bottom, 80)
    }
}
