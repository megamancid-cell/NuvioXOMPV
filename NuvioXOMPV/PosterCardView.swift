import SwiftUI

struct PosterCardView: View {
    let item: MetaPreview
    var width: CGFloat = 128
    var progress: Double? = nil
    var badgeText: String? = nil
    var isWatched: Bool = false
    var dimIfWatched: Bool = true

    @AppStorage("xo.posterCornerRadius") private var storedCornerRadius: Double = 12
    @AppStorage("xo.showPosterRatings") private var showPosterRatings: Bool = true
    @State private var posterRevealed: Bool = false

    private var aspectRatio: CGFloat {
        switch item.posterShape ?? .poster {
        case .poster: return 2.0 / 3.0
        case .square: return 1.0
        case .landscape: return 16.0 / 9.0
        }
    }

    private var footerLeftText: String? {
        let parts = [item.yearText, item.genres?.first].compactMap { $0?.nonEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: " | ")
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            CachedAsyncImage(url: URL(string: item.poster ?? item.background ?? "")) { image in
                image
                    .resizable()
                    .scaledToFill()
                    .opacity(posterRevealed ? 1.0 : 0.0)
                    .scaleEffect(posterRevealed ? 1.0 : 1.04)
                    .blur(radius: posterRevealed ? 0 : 8)
                    .onAppear {
                        if !posterRevealed {
                            withAnimation(.easeOut(duration: 0.28)) {
                                posterRevealed = true
                            }
                        }
                    }
            } placeholder: {
                placeholder
            }
            .frame(width: width, height: width / aspectRatio)
            .clipped()

            // Subtle bottom gradient vignette for inline metadata (CodeineXO card style)
            LinearGradient(
                colors: [.clear, .black.opacity(0.42), .black.opacity(0.84)],
                startPoint: .center,
                endPoint: .bottom
            )

            // Top-left Watched / Top-right episode badge
            VStack {
                HStack {
                    if isWatched {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white, .green)
                            .padding(7)
                    }
                    Spacer()
                    if let badgeText {
                        Text(badgeText)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(7)
                    }
                }
                Spacer()
            }

            // Bottom inline metadata row: "1981 | Action   ★ 77"
            VStack(spacing: 5) {
                HStack(spacing: 4) {
                    if let left = footerLeftText {
                        Text(left)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 4)
                    if let rating = item.imdbRating?.nonEmpty {
                        HStack(spacing: 2) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8.5))
                                .foregroundStyle(.yellow)
                            Text(rating)
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .padding(.horizontal, 8)

                if let progress, progress > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.25))
                            Capsule()
                                .fill(Color.white)
                                .frame(width: max(6, geo.size.width * min(max(progress, 0), 1)))
                        }
                    }
                    .frame(height: 3)
                    .padding(.horizontal, 8)
                }
            }
            .padding(.bottom, 7)
        }
        .frame(width: width, height: width / aspectRatio)
        .clipShape(RoundedRectangle(cornerRadius: CGFloat(storedCornerRadius), style: .continuous))
        .opacity(isWatched && dimIfWatched ? 0.55 : 1.0)
        .overlay(
            RoundedRectangle(cornerRadius: CGFloat(storedCornerRadius), style: .continuous)
                .strokeBorder(.white.opacity(0.14), lineWidth: 0.75)
        )
    }

    private var placeholder: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [Color(hex: 0x1E212A), Color(hex: 0x13151B)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                VStack(spacing: 6) {
                    Image(systemName: item.type == "series" ? "tv" : "film")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.28))
                    Text(item.name)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 8)
                }
            }
    }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}
