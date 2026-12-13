import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct LiveTVView: View {
    @EnvironmentObject private var store: NuvioXOStore

    @State private var selectedGroup: String = "All"
    @State private var searchText: String = ""
    @State private var showPlaylistSheet: Bool = false
    @State private var showEPGSheet: Bool = false
    @State private var showFilePicker: Bool = false
    @State private var showManagePlaylists: Bool = false
    @State private var showPasteM3USheet: Bool = false
    @State private var pastePlaylistName: String = ""
    @State private var pastePlaylistText: String = "" 
    @State private var playlistInput: String = ""
    @State private var epgInput: String = ""

    private var groups: [String] {
        var unique = Set<String>()
        for channel in store.liveChannels {
            for g in channel.groupList {
                unique.insert(g)
            }
        }
        var result = ["All"]
        if !store.liveFavoriteIDs.isEmpty { result.append("★ Favorites") }
        if !store.liveRecentIDs.isEmpty { result.append("Recent") }
        result.append(contentsOf: unique.sorted())
        return result
    }

    private var filteredChannels: [LiveChannel] {
        let base: [LiveChannel]
        if selectedGroup == "★ Favorites" {
            base = store.liveChannels.filter { store.isLiveFavorite($0) }
        } else if selectedGroup == "Recent" {
            let map = Dictionary(uniqueKeysWithValues: store.liveChannels.map { ($0.id, $0) })
            base = store.liveRecentIDs.compactMap { map[$0] }
        } else if selectedGroup == "All" {
            base = store.liveChannels
        } else {
            base = store.liveChannels.filter { $0.groupList.contains(selectedGroup) }
        }

        if searchText.isEmpty { return base }
        return base.filter {
            $0.cleanName.localizedCaseInsensitiveContains(searchText)
                || $0.group.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            if store.isLoadingLiveTV {
                ProgressView("Loading Live TV channels…")
                    .tint(store.theme.accent)
            } else if store.liveChannels.isEmpty {
                emptyState
            } else {
                VStack(spacing: 0) {
                    if let err = store.liveTVError, !err.isEmpty {
                        HStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(err)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.9))
                                .lineLimit(2)
                            Spacer()
                            Button {
                                store.liveTVError = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.orange.opacity(0.18))
                    }

                    groupFilterBar

                    List(filteredChannels) { channel in
                        HStack(spacing: 12) {
                            Button {
                                playChannel(channel)
                            } label: {
                                channelRowContent(channel)
                            }
                            .buttonStyle(.plain)

                            Button {
                                withAnimation(.snappy) {
                                    store.toggleLiveFavorite(channel)
                                }
                            } label: {
                                Image(systemName: store.isLiveFavorite(channel) ? "star.fill" : "star")
                                    .font(.subheadline)
                                    .foregroundStyle(store.isLiveFavorite(channel) ? .yellow : .white.opacity(0.38))
                                    .padding(6)
                            }
                            .buttonStyle(.plain)
                        }
                        .contextMenu {
                            Button {
                                playChannel(channel)
                            } label: {
                                Label("Play Channel", systemImage: "play.fill")
                            }
                            Button {
                                store.toggleLiveFavorite(channel)
                            } label: {
                                Label(
                                    store.isLiveFavorite(channel) ? "Remove Favorite" : "Add to Favorites",
                                    systemImage: store.isLiveFavorite(channel) ? "star.slash" : "star"
                                )
                            }
                            Button {
                                UIPasteboard.general.string = channel.streamURL
                            } label: {
                                Label("Copy Stream URL", systemImage: "doc.on.doc")
                            }
                        }
                        .listRowBackground(store.theme.elevated)
                    }
                    .scrollContentBackground(.hidden)
                    .refreshable {
                        await store.refreshAllLivePlaylists()
                    }
                }
            }
        }
        .navigationTitle("Live TV")
        .searchable(text: $searchText, prompt: "Filter channels")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showFilePicker = true
                    } label: {
                        Label("Import .m3u / .m3u8 File", systemImage: "doc.badge.plus")
                    }

                    Button {
                        playlistInput = ""
                        showPlaylistSheet = true
                    } label: {
                        Label("Add M3U Playlist URL", systemImage: "link.badge.plus")
                    }

                    Button {
                        pastePlaylistName = ""
                        pastePlaylistText = ""
                        showPasteM3USheet = true
                    } label: {
                        Label("Paste M3U Text or Stream", systemImage: "doc.on.clipboard")
                    }

                    if !store.livePlaylists.isEmpty {
                        Button {
                            showManagePlaylists = true
                        } label: {
                            Label("Manage Playlists (\(store.livePlaylists.count))", systemImage: "list.bullet.rectangle")
                        }
                    }

                    Button {
                        epgInput = store.liveEPGURL
                        showEPGSheet = true
                    } label: {
                        Label("Set XMLTV EPG URL", systemImage: "calendar.badge.clock")
                    }

                    if !store.liveChannels.isEmpty {
                        Button {
                            Task { await store.refreshLiveEPG() }
                        } label: {
                            Label("Refresh TV Guide (EPG)", systemImage: "arrow.clockwise")
                        }
                    }
                } label: {
                    Image(systemName: "antenna.radiowaves.left.and.right")
                }
            }
        }
        .alert("Add M3U Playlist URL", isPresented: $showPlaylistSheet) {
            TextField("https://example.com/playlist.m3u", text: $playlistInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Add") {
                Task { await store.loadLiveTV(from: playlistInput) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enter an M3U or M3U8 playlist URL to add its channels to Live TV.")
        }
        .sheet(isPresented: $showManagePlaylists) {
            LivePlaylistsSheet(
                onAddURL: {
                    showManagePlaylists = false
                    playlistInput = ""
                    showPlaylistSheet = true
                },
                onImportFile: {
                    showManagePlaylists = false
                    showFilePicker = true
                },
                onPasteM3U: {
                    showManagePlaylists = false
                    pastePlaylistName = ""
                    pastePlaylistText = ""
                    showPasteM3USheet = true
                }
            )
            .environmentObject(store)
        }
        .sheet(isPresented: $showPasteM3USheet) {
            PasteM3USheet(
                name: $pastePlaylistName,
                rawText: $pastePlaylistText,
                onAdd: {
                    store.loadLiveTV(fromRawText: pastePlaylistText, name: pastePlaylistName)
                    showPasteM3USheet = false
                }
            )
        }
        .alert("XMLTV EPG Guide URL", isPresented: $showEPGSheet) {
            TextField("https://iptv-org.github.io/epg/guides/us.xml", text: $epgInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Save & Refresh") {
                store.liveEPGURL = epgInput.trimmingCharacters(in: .whitespacesAndNewlines)
                Task { await store.refreshLiveEPG() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enter an XMLTV EPG URL to show Now & Next program info.")
        }
        .sheet(isPresented: $showFilePicker) {
            M3UDocumentPicker { data, fileName in
                store.loadLiveTV(fromData: data, fileName: fileName)
            }
        }
        .task {
            if !store.liveChannels.isEmpty && store.liveEPG.isEmpty {
                await store.refreshLiveEPG()
            }
        }
    }

    private func playChannel(_ channel: LiveChannel) {
        guard let url = URL(string: channel.streamURL) else { return }
        store.recordLiveRecent(channel)
        let epg = store.currentAndNextEPG(for: channel)
        let sub = epg.current.map { "\($0.title) · \(channel.group)" } ?? channel.group
        store.startPlayback(
            title: channel.cleanName,
            subtitle: sub,
            url: url,
            headers: channel.headers,
            meta: nil,
            videoId: nil,
            season: nil,
            episode: nil,
            resumePosition: 0
        )
    }

    private var groupFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(groups, id: \.self) { group in
                    let isSelected = selectedGroup == group
                    Button {
                        withAnimation(.snappy) { selectedGroup = group }
                    } label: {
                        Text(group)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(isSelected ? .black : .white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(
                                isSelected ? AnyShapeStyle(Color.white) : AnyShapeStyle(store.theme.card),
                                in: Capsule()
                            )
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private func channelRowContent(_ channel: LiveChannel) -> some View {
        let epg = store.currentAndNextEPG(for: channel)

        return HStack(spacing: 12) {
            AsyncImage(url: URL(string: channel.logoURL ?? "")) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit().padding(4)
                default:
                    Image(systemName: "tv")
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 48, height: 48)
            .background(store.theme.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(channel.cleanName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    if let q = channel.qualityBadge {
                        Text(q)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(store.theme.accent)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(store.theme.accent.opacity(0.16), in: Capsule())
                    }

                    if channel.isGeoBlocked {
                        Text("GEO")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.orange.opacity(0.16), in: Capsule())
                    }
                }

                if let current = epg.current {
                    Text("Now: \(current.title)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.12))
                            Capsule()
                                .fill(store.theme.accent)
                                .frame(width: max(4, geo.size.width * current.progressFraction))
                        }
                    }
                    .frame(height: 3)
                } else {
                    Text(channel.groupList.joined(separator: " • "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            Image(systemName: "play.fill")
                .font(.caption)
                .foregroundStyle(store.theme.accent)
        }
        .padding(.vertical, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "tv.badge.wifi")
                .font(.system(size: 44))
                .foregroundStyle(store.theme.accent)
            Text("No Live TV Playlist")
                .font(.headline)
            Text(store.liveTVError ?? "Import a local .m3u / .m3u8 file from Files or enter an M3U playlist URL.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            VStack(spacing: 10) {
                Button {
                    showFilePicker = true
                } label: {
                    Label("Import .m3u / .m3u8 File", systemImage: "doc.badge.plus")
                        .frame(maxWidth: 230)
                }
                .buttonStyle(.borderedProminent)
                .tint(store.theme.accent)

                Button {
                    playlistInput = store.m3uPlaylistURL
                    showPlaylistSheet = true
                } label: {
                    Label("Enter Playlist URL", systemImage: "link")
                        .frame(maxWidth: 230)
                }
                .buttonStyle(.bordered)
                .tint(.white)
            }
        }
    }
}

private struct LivePlaylistsSheet: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    let onAddURL: () -> Void
    let onImportFile: () -> Void
    let onPasteM3U: () -> Void

    private let suggestedPlaylists: [(name: String, url: String)] = [
        ("Free-TV (World)", "https://raw.githubusercontent.com/Free-TV/IPTV/master/playlist.m3u8"),
        ("iptv-org (US)", "https://iptv-org.github.io/iptv/countries/us.m3u"),
        ("iptv-org (All Categories)", "https://iptv-org.github.io/iptv/index.category.m3u")
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(store.livePlaylists) { playlist in
                        HStack(spacing: 12) {
                            Image(systemName: playlist.url == nil ? "doc.text.fill" : "link")
                                .foregroundStyle(playlist.isEnabled ? store.theme.accent : .secondary)
                                .frame(width: 24)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(playlist.name)
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                Text("\(playlist.channels.count) channels" + (playlist.url != nil ? " • URL" : " • Local"))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Toggle("", isOn: Binding(
                                get: { playlist.isEnabled },
                                set: { _ in store.toggleLivePlaylist(playlist.id) }
                            ))
                            .labelsHidden()
                            .tint(store.theme.accent)
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            Button(role: .destructive) {
                                store.removeLivePlaylist(playlist.id)
                            } label: {
                                Label("Remove", systemImage: "trash")
                            }
                        }
                    }
                } header: {
                    Text("Active Sources (\(store.liveChannels.count) total channels)")
                }

                Section {
                    Button(action: onImportFile) {
                        Label("Import .m3u / .m3u8 File", systemImage: "doc.badge.plus")
                    }
                    Button(action: onAddURL) {
                        Label("Add M3U Playlist URL", systemImage: "link.badge.plus")
                    }
                    Button(action: onPasteM3U) {
                        Label("Paste M3U Text or Stream", systemImage: "doc.on.clipboard")
                    }
                    Button {
                        Task { await store.refreshAllLivePlaylists() }
                    } label: {
                        Label("Refresh URL Playlists", systemImage: "arrow.clockwise")
                    }
                    if !store.liveChannels.isEmpty {
                        ShareLink(
                            item: store.exportMergedM3U(),
                            subject: Text("NuvioXO Merged Live TV Playlist"),
                            message: Text("Merged M3U playlist (\(store.liveChannels.count) channels)")
                        ) {
                            Label("Export / Share Merged M3U", systemImage: "square.and.arrow.up")
                        }
                    }
                }

                Section("Suggested Free Playlists") {
                    ForEach(suggestedPlaylists, id: \.url) { item in
                        let alreadyAdded = store.livePlaylists.contains(where: { $0.url == item.url })
                        Button {
                            Task { await store.loadLiveTV(from: item.url, name: item.name) }
                        } label: {
                            HStack {
                                Text(item.name)
                                Spacer()
                                Image(systemName: alreadyAdded ? "checkmark.circle.fill" : "plus.circle")
                                    .foregroundStyle(alreadyAdded ? .green : store.theme.accent)
                            }
                        }
                        .disabled(alreadyAdded)
                    }
                }
            }
            .navigationTitle("M3U Playlists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct PasteM3USheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var name: String
    @Binding var rawText: String
    let onAdd: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Playlist or Channel Name") {
                    TextField("e.g. Cinemax / Extra Channels", text: $name)
                }
                Section {
                    TextEditor(text: $rawText)
                        .frame(minHeight: 180)
                        .font(.caption.monospaced())
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: {
                    Text("Paste #EXTM3U / #EXTINF text or a direct .m3u8 stream URL")
                }
            }
            .navigationTitle("Paste M3U")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") { onAdd() }
                        .disabled(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

private struct M3UDocumentPicker: UIViewControllerRepresentable {
    let onPickData: (Data, String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onPickData: onPickData)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        var types: [UTType] = [.m3uPlaylist, .plainText, .text, .data]
        if let m3u = UTType(filenameExtension: "m3u") { types.insert(m3u, at: 0) }
        if let m3u8 = UTType(filenameExtension: "m3u8") { types.insert(m3u8, at: 0) }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.allowsMultipleSelection = false
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPickData: (Data, String) -> Void
        init(onPickData: @escaping (Data, String) -> Void) {
            self.onPickData = onPickData
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed { url.stopAccessingSecurityScopedResource() }
            }
            if let data = try? Data(contentsOf: url) {
                onPickData(data, url.lastPathComponent)
            }
        }
    }
}
