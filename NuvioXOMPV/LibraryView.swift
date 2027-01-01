import SwiftUI

struct LibraryView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let namespace: Namespace.ID

    @State private var segment: LibrarySegment = .saved
    @Namespace private var libraryTabNamespace

    enum LibrarySegment: String, CaseIterable, Identifiable {
        case saved = "Saved"
        case watching = "Watching"
        case watched = "Watched"
        case cloud = "Cloud"
        case downloads = "Downloads"
        case calendar = "Calendar"

        var id: String { rawValue }
    }

    private let columns = [GridItem(.adaptive(minimum: 104), spacing: 12)]

    private var filteredItems: [MetaPreview] {
        switch segment {
        case .saved: return store.libraryItems
        case .watching: return store.continueWatching.map(\.meta)
        case .watched: return store.watchedItems
        case .cloud: return store.cloudLibraryItems
        case .downloads, .calendar: return []
        }
    }

    private var isEmptyCurrentSegment: Bool {
        switch segment {
        case .saved, .watching, .watched: return filteredItems.isEmpty
        case .cloud: return store.cloudLibraryItems.isEmpty && !store.isLoadingCloudLibrary
        case .downloads: return store.downloads.isEmpty
        case .calendar: return store.releaseCalendar.isEmpty && !store.isLoadingCalendar
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            if isEmptyCurrentSegment {
                VStack(spacing: 12) {
                    headerSection
                    Spacer()
                    emptyStateView
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if segment == .saved || segment == .watching || segment == .watched {
                            watchStatsCard
                        }
                        switch segment {
                        case .saved, .watching, .watched, .cloud:
                            posterGrid
                        case .downloads:
                            downloadsList
                        case .calendar:
                            calendarList
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 96)
                    .padding(.bottom, 100)
                }
                .xoTrackScrollCollapse()
                .refreshable {
                    if segment == .calendar {
                        await store.refreshReleaseCalendar()
                    } else if segment == .cloud {
                        await store.refreshCloudLibrary()
                    }
                }
            }

            if !isEmptyCurrentSegment {
                topFadeOverlay
                    .allowsHitTesting(false)
                headerSection
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task {
            await store.hydrateLibraryMetadataIfNeeded()
        }
        .onChange(of: segment) { _, newSeg in
            if newSeg == .calendar && store.releaseCalendar.isEmpty {
                Task {
                    await store.refreshReleaseCalendar()
                }
            } else if newSeg == .cloud && store.cloudLibraryItems.isEmpty {
                Task {
                    await store.refreshCloudLibrary()
                }
            }
        }
    }

    @ViewBuilder
    private var emptyStateView: some View {
        switch segment {
        case .cloud:
            ContentUnavailableView(
                "No Cloud Titles Yet",
                systemImage: "cloud",
                description: Text("Connect Real-Debrid or WebDAV in Settings → Debrid & Cloud to match your cloud files as posters.")
            )
        case .watched:
            ContentUnavailableView(
                "No Watched Titles Yet",
                systemImage: "checkmark.circle",
                description: Text("Titles you finish or mark as watched will appear here.")
            )
        case .downloads:
            ContentUnavailableView(
                "No Offline Downloads",
                systemImage: "arrow.down.circle",
                description: Text("Tap the download icon on any stream to save it for offline playback.")
            )
        case .calendar:
            ContentUnavailableView(
                "No Upcoming Episodes",
                systemImage: "calendar",
                description: Text("Add series to your Library or Continue Watching to track upcoming air dates.")
            )
        default:
            ContentUnavailableView(
                "Your \(segment.rawValue) List is Empty",
                systemImage: "rectangle.stack",
                description: Text("Titles you save, start watching, or finish will appear here.")
            )
        }
    }

    private var watchStatsCard: some View {
        let stats = store.watchStats
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(store.theme.accent)
                Text("Watch Stats")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Spacer()
                if !stats.topGenres.isEmpty {
                    Text(stats.topGenres.prefix(2).joined(separator: " · "))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 10) {
                watchStatTile(value: "\(stats.totalWatched)", label: "Watched")
                watchStatTile(value: "\(stats.estimatedHours)h", label: "Est. Time")
                watchStatTile(value: "\(stats.moviesWatched)", label: "Movies")
                watchStatTile(value: "\(stats.seriesWatched)", label: "Series")
            }
        }
        .padding(14)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.75)
        )
    }

    private func watchStatTile(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.headline.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var posterGrid: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            ForEach(filteredItems) { item in
                NavigationLink {
                    DetailsView(preview: item)
                        .xoZoomTransition(id: "lib-\(item.stableKey)", namespace: namespace)
                } label: {
                    PosterCardView(
                        item: item,
                        width: 104,
                        isWatched: store.isWatched(item),
                        dimIfWatched: false,
                        enableContextMenu: false
                    )
                    .xoMatchedSource(id: "lib-\(item.stableKey)", namespace: namespace)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    if segment == .saved {
                        Button(role: .destructive) {
                            store.toggleLibrary(item)
                        } label: {
                            Label("Remove from Saved", systemImage: "trash")
                        }
                    } else if segment == .watched {
                        Button(role: .destructive) {
                            store.toggleWatched(item)
                        } label: {
                            Label("Unmark as Watched", systemImage: "eye.slash")
                        }
                    }
                }
            }
        }
    }

    private var downloadsList: some View {
        LazyVStack(spacing: 12) {
            ForEach(store.downloads) { item in
                HStack(spacing: 12) {
                    if let poster = item.meta.posterURL {
                        AsyncImage(url: poster) { phase in
                            if case .success(let img) = phase {
                                img.resizable().scaledToFill()
                            } else {
                                Color.white.opacity(0.08)
                            }
                        }
                        .frame(width: 54, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        if let sub = item.subtitle, !sub.isEmpty {
                            Text(sub)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        switch item.state {
                        case .downloading:
                            ProgressView(value: item.progress)
                                .tint(store.theme.accent)
                            HStack {
                                Text("\(Int(item.progress * 100))%")
                                if !item.formattedSize.isEmpty {
                                    Text("• \(item.formattedSize)")
                                }
                            }
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)

                        case .completed:
                            HStack(spacing: 6) {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                Text(item.formattedSize.isEmpty ? "Ready Offline" : item.formattedSize)
                                    .foregroundStyle(.secondary)
                            }
                            .font(.caption2.weight(.semibold))

                        case .failed:
                            Text(item.errorMessage ?? "Download failed")
                                .font(.caption2)
                                .foregroundStyle(.red)
                                .lineLimit(1)
                        }
                    }

                    Spacer()

                    if item.state == .completed {
                        Button {
                            store.playDownloadedItem(item)
                        } label: {
                            Image(systemName: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.black)
                                .frame(width: 36, height: 36)
                                .background(.white, in: Circle())
                        }
                    }

                    Button(role: .destructive) {
                        store.removeDownload(item)
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .foregroundStyle(.red.opacity(0.9))
                            .frame(width: 34, height: 34)
                            .background(Color.white.opacity(0.08), in: Circle())
                    }
                }
                .padding(12)
                .xoLiquidGlass(enabled: true, style: store.glassStyle, cornerRadius: 16)
            }
        }
    }

    private var calendarList: some View {
        LazyVStack(spacing: 12) {
            if store.isLoadingCalendar {
                ProgressView("Checking upcoming episodes…")
                    .tint(.white)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 24)
            }

            ForEach(store.releaseCalendar) { entry in
                NavigationLink {
                    DetailsView(preview: entry.show)
                } label: {
                    HStack(spacing: 12) {
                        if let poster = entry.show.posterURL {
                            AsyncImage(url: poster) { phase in
                                if case .success(let img) = phase {
                                    img.resizable().scaledToFill()
                                } else {
                                    Color.white.opacity(0.08)
                                }
                            }
                            .frame(width: 54, height: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(relativeAirDateLabel(entry.airDate))
                                .font(.caption2.weight(.heavy))
                                .foregroundStyle(store.theme.accent)

                            Text(entry.show.name)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            Text("S\(entry.season) E\(entry.episode) • \(entry.episodeTitle)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.85))
                                .lineLimit(1)

                            if let ov = entry.overview, !ov.isEmpty {
                                Text(ov)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .xoLiquidGlass(enabled: true, style: store.glassStyle, cornerRadius: 16)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func relativeAirDateLabel(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "TODAY" }
        if cal.isDateInTomorrow(date) { return "TOMORROW" }
        if cal.isDateInYesterday(date) { return "YESTERDAY" }
        let startToday = cal.startOfDay(for: Date())
        let startTarget = cal.startOfDay(for: date)
        let days = cal.dateComponents([.day], from: startToday, to: startTarget).day ?? 0
        let formatted = date.formatted(date: .abbreviated, time: .omitted)
        if days > 0 {
            return "IN \(days) DAYS • \(formatted.uppercased())"
        } else {
            return "\(-days) DAYS AGO • \(formatted.uppercased())"
        }
    }

    private var topFadeOverlay: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.0),
                            .init(color: .black.opacity(0.85), location: 0.58),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            LinearGradient(
                stops: [
                    .init(color: (store.amoledEnabled ? Color.black : store.theme.background).opacity(0.75), location: 0.0),
                    .init(color: (store.amoledEnabled ? Color.black : store.theme.background).opacity(0.35), location: 0.65),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(height: 155)
        .ignoresSafeArea(edges: .top)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Library")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.top, 6)

            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(LibrarySegment.allCases) { seg in
                            let isSelected = segment == seg
                            Button {
                                guard segment != seg else { return }
                                XOHaptics.selection()
                                withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                                    segment = seg
                                    proxy.scrollTo(seg.id, anchor: .center)
                                }
                            } label: {
                                Text(seg.rawValue)
                                    .font(.footnote.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? .white : .white.opacity(0.68))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background {
                                        if isSelected {
                                            Capsule()
                                                .fill(store.theme.accent.opacity(0.28))
                                                .overlay(
                                                    Capsule().strokeBorder(store.theme.accent.opacity(0.55), lineWidth: 0.85)
                                                )
                                                .matchedGeometryEffect(id: "libraryTabPill", in: libraryTabNamespace)
                                        } else {
                                            Capsule()
                                                .fill(Color.white.opacity(0.07))
                                                .overlay(
                                                    Capsule().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.65)
                                                )
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .id(seg.id)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 2)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.03),
                            .init(color: .black, location: 0.93),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            }
        }
    }
}
