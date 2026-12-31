import SwiftUI
import UIKit

struct PosterCardView: View {
    let item: MetaPreview
    var width: CGFloat = 128
    var progress: Double? = nil
    var badgeText: String? = nil
    var isWatched: Bool = false
    var dimIfWatched: Bool = true
    var enableContextMenu: Bool = true

    @EnvironmentObject private var store: NuvioXOStore
    @AppStorage("xo.posterCornerRadius") private var storedCornerRadius: Double = 12
    @AppStorage("xo.showPosterRatings") private var showPosterRatings: Bool = true
    @State private var posterRevealed: Bool = false
    @State private var showQuickTrailer: Bool = false
    @State private var quickTrailerKey: String? = nil
    @State private var isLoadingTrailer: Bool = false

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
                stops: [
                    .init(color: .clear, location: 0.44),
                    .init(color: .black.opacity(0.44), location: 0.78),
                    .init(color: .black.opacity(0.86), location: 1.0)
                ],
                startPoint: .top,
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
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(
                                Capsule().strokeBorder(.white.opacity(0.20), lineWidth: 0.6)
                            )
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
                    if showPosterRatings, let rating = item.imdbRating?.nonEmpty {
                        HStack(spacing: 2) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 8.5))
                                .foregroundStyle(.yellow)
                            Text(rating)
                                .font(.system(size: 9.5, weight: .bold).monospacedDigit())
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
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.26), .white.opacity(0.08), .white.opacity(0.04)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
        )
        .shadow(color: .black.opacity(0.32), radius: 8, y: 4)
        .sheet(isPresented: $showQuickTrailer) {
            NavigationStack {
                ZStack {
                    Color.black.ignoresSafeArea()
                    if isLoadingTrailer {
                        ProgressView("Loading trailer…")
                            .tint(.white)
                            .foregroundStyle(.white)
                    } else if let key = quickTrailerKey, !key.isEmpty {
                        YouTubeAutoplayEmbedView(videoKey: key, isMuted: false)
                            .aspectRatio(16 / 9, contentMode: .fit)
                            .padding(.horizontal, 12)
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "film.slash")
                                .font(.title2)
                                .foregroundStyle(.secondary)
                            Text("No trailer found for \(item.name).")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .navigationTitle(item.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { showQuickTrailer = false }
                    }
                }
            }
            .presentationDetents([.medium])
            .preferredColorScheme(.dark)
        }
        .contextMenu {
            if enableContextMenu {
                Button {
                    showQuickTrailer = true
                    if quickTrailerKey == nil {
                        isLoadingTrailer = true
                        Task {
                            let details = await store.fetchDetails(for: item)
                            await MainActor.run {
                                quickTrailerKey = details?.primaryYouTubeTrailerId
                                isLoadingTrailer = false
                            }
                        }
                    }
                } label: {
                    Label("Quick Trailer Preview", systemImage: "play.rectangle.fill")
                }
                Divider()
                Button {
                    store.toggleLibrary(item)
                } label: {
                    Label(
                        store.isInLibrary(item) ? "Remove from Saved" : "Save to Library",
                        systemImage: store.isInLibrary(item) ? "bookmark.slash" : "bookmark"
                    )
                }
                Button {
                    store.toggleWatched(item)
                } label: {
                    Label(
                        store.isWatched(item) ? "Unmark Watched" : "Mark Watched",
                        systemImage: store.isWatched(item) ? "eye.slash" : "checkmark.circle"
                    )
                }
                Divider()
                Button {
                    store.setTitleFeedback(1, for: item)
                } label: {
                    Label(
                        store.titleFeedback(for: item) == 1 ? "Remove Love" : "Love This",
                        systemImage: store.titleFeedback(for: item) == 1 ? "hand.thumbsup.fill" : "hand.thumbsup"
                    )
                }
                Button {
                    store.setTitleFeedback(-1, for: item)
                } label: {
                    Label(
                        store.titleFeedback(for: item) == -1 ? "Remove Dislike" : "Show Less Like This",
                        systemImage: store.titleFeedback(for: item) == -1 ? "hand.thumbsdown.fill" : "hand.thumbsdown"
                    )
                }
                Button(role: .destructive) {
                    store.hideTitleOnHome(item)
                } label: {
                    Label("Hide from Home", systemImage: "eye.slash")
                }
                Divider()
                Button {
                    UIPasteboard.general.string = item.name
                } label: {
                    Label("Copy Title", systemImage: "doc.on.doc")
                }
                if item.id.hasPrefix("tt") {
                    let imdb = item.id.split(separator: ":").first.map(String.init) ?? item.id
                    Button {
                        UIPasteboard.general.string = imdb
                    } label: {
                        Label("Copy IMDb ID", systemImage: "number")
                    }
                }
            }
        }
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
