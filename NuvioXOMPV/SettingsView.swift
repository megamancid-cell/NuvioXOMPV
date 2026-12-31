import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @State private var showXperienceSheet: Bool = false
    @State private var showAccountSheet: Bool = false
    @State private var showBackupImporter: Bool = false
    @State private var showBulkImportSheet: Bool = false
    @State private var showPasteJSONSheet: Bool = false
    @State private var backupStatusMessage: String?
    @State private var tmdbTestStatus: String?
    @State private var tmdbTestOK: Bool = false
    @State private var isTestingTMDB: Bool = false
    @State private var expandedSections: Set<String> = ["Layout & Interface", "Sources & Live TV"]
    @State private var cachedBackupJSON: String = "{}"
    @State private var isPreparingBackup: Bool = false

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL,
                amoled: store.amoledEnabled
            )

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    accountHeroCard

                    themeSwatchBar

                    appIconPickerCard

                    settingsCard(title: "Layout & Interface", icon: "square.grid.2x2.fill", iconColor: .blue) {
                        NavigationLink {
                            LayoutSettingsView()
                        } label: {
                            navRow(
                                icon: "rectangle.3.offgrid.fill",
                                color: .blue,
                                title: "Layout",
                                detail: store.tabBarModeRaw,
                                detailColor: store.theme.accent
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    settingsCard(title: "Backup & Restore", icon: "externaldrive.fill.badge.icloud", iconColor: .cyan) {
                        Button {
                            showBackupImporter = true
                        } label: {
                            navRow(
                                icon: "square.and.arrow.down.fill",
                                color: store.theme.accent,
                                title: "Import Nuvio Backup (.json)",
                                detail: "One-tap restore"
                            )
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        Button {
                            showBulkImportSheet = true
                        } label: {
                            navRow(
                                icon: "text.badge.plus",
                                color: .indigo,
                                title: "Bulk Paste Addon URLs",
                                detail: "Multiple links"
                            )
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        Button {
                            showPasteJSONSheet = true
                        } label: {
                            navRow(
                                icon: "doc.text.fill",
                                color: .teal,
                                title: "Paste Backup JSON",
                                detail: "Direct paste"
                            )
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        ShareLink(
                            item: cachedBackupJSON,
                            subject: Text("NuvioXO Settings Backup"),
                            message: Text("Nuvio settings backup JSON")
                        ) {
                            navRow(
                                icon: "square.and.arrow.up.fill",
                                color: .green,
                                title: "Export Nuvio Backup (.json)",
                                detail: isPreparingBackup ? "Preparing..." : "Share / Save"
                            )
                        }
                        .buttonStyle(.plain)
                        .task {
                            isPreparingBackup = true
                            cachedBackupJSON = store.exportNuvioBackupJSON()
                            isPreparingBackup = false
                        }

                        if let backupStatusMessage {
                            Text(backupStatusMessage)
                                .font(.caption)
                                .foregroundStyle(store.theme.accent)
                                .padding(.horizontal, 14)
                                .padding(.bottom, 10)
                        }
                    }

                    settingsCard(title: "Sources & Live TV", icon: "sparkles.tv.fill", iconColor: store.theme.accent) {
                        Button {
                            showXperienceSheet = true
                        } label: {
                            navRow(
                                icon: "sparkles.tv.fill",
                                color: .purple,
                                title: "Xperience Profile",
                                detail: store.isXperienceConnected ? "Connected" : "Set Up",
                                detailColor: store.isXperienceConnected ? store.theme.accent : .secondary
                            )
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        NavigationLink {
                            AddonsView()
                        } label: {
                            navRow(
                                icon: "puzzlepiece.extension.fill",
                                color: .orange,
                                title: "Stremio Addons",
                                detail: "\(store.addons.filter(\.enabled).count) active"
                            )
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        NavigationLink {
                            PluginsView()
                        } label: {
                            navRow(
                                icon: "shippingbox.fill",
                                color: .indigo,
                                title: "Plugins",
                                detail: "\(store.pluginRepositories.reduce(0) { $0 + $1.providers.count }) providers"
                            )
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        NavigationLink {
                            LiveTVView()
                        } label: {
                            navRow(
                                icon: "tv.fill",
                                color: .mint,
                                title: "Live TV (M3U)",
                                detail: store.liveChannels.isEmpty ? "Configure" : "\(store.liveChannels.count) ch"
                            )
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        toggleRow(
                            icon: "antenna.radiowaves.left.and.right",
                            color: .teal,
                            title: "EPG Auto-Detect",
                            isOn: $store.liveTVEpgAutoDetect
                        )
                    }

                    settingsCard(title: "Home & Hero", icon: "rectangle.stack.fill", iconColor: .pink) {
                        pickerRow(icon: "photo.artframe", color: .pink, title: "Hero Display Mode", selection: $store.heroModeRaw) {
                            ForEach(HeroDisplayMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode.rawValue)
                            }
                        }

                        if store.heroMode != .off {
                            cardDivider
                            toggleRow(icon: "paintpalette.fill", color: .purple, title: "Hero Adaptive Color Bleed", isOn: $store.heroAdaptiveBackground)
                            cardDivider
                            toggleRow(icon: "play.tv.fill", color: .red, title: "Hero Trailer Autoplay", isOn: $store.heroTrailerAutoplay)
                            if store.heroTrailerAutoplay {
                                cardDivider
                                toggleRow(icon: "speaker.wave.2.fill", color: .orange, title: "Start with Sound", isOn: $store.heroTrailerStartWithSound)
                                cardDivider
                                HStack {
                                    iconBadge("timer", color: .yellow)
                                    Text("Trailer Start Delay")
                                        .font(.subheadline)
                                    Spacer()
                                    Stepper("\(store.heroTrailerDelaySeconds)s", value: $store.heroTrailerDelaySeconds, in: 0...10)
                                        .fixedSize()
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                            }
                        }

                        cardDivider
                        toggleRow(icon: "tv.and.mediabox", color: .blue, title: "Streaming Service Hero Cards", isOn: $store.showStreamingHeroCards)
                        cardDivider
                        toggleRow(icon: "clock.arrow.circlepath", color: .green, title: "Show Continue Watching", isOn: $store.showContinueWatching)
                        cardDivider
                        toggleRow(icon: "star.fill", color: .yellow, title: "Show Poster Ratings", isOn: $store.showPosterRatings)
                        cardDivider
                        sliderRow(
                            icon: "square.on.square",
                            color: .indigo,
                            title: "Poster Corner Radius",
                            valueText: "\(Int(store.posterCornerRadius))pt",
                            value: $store.posterCornerRadius,
                            range: 6...18,
                            step: 2
                        )
                    }

                    settingsCard(title: "Appearance & Liquid Glass", icon: "wand.and.stars", iconColor: .purple) {
                        pickerRow(icon: "sparkles", color: .cyan, title: "Glass UI Style", selection: $store.glassStyleRaw) {
                            ForEach(GlassUIStyle.allCases) { style in
                                Text(style.rawValue).tag(style.rawValue)
                            }
                        }
                        cardDivider
                        toggleRow(icon: "dock.rectangle", color: .blue, title: "Collapsible Tab Bar", isOn: $store.collapsibleTabBarEnabled)
                        cardDivider
                        toggleRow(icon: "square.3.layers.3d", color: .purple, title: "Liquid Glass Surfaces", isOn: $store.glassUIEnabled)
                        cardDivider
                        toggleRow(icon: "sun.max.fill", color: .orange, title: "Aura Dynamic Background", isOn: $store.dynamicBackgroundEnabled)
                        cardDivider
                        toggleRow(icon: "underline", color: store.theme.accent, title: "Catalog Accent Underline", isOn: $store.accentUnderlineEnabled)
                        cardDivider
                        toggleRow(icon: "eye.slash", color: .gray, title: "Dim Watched on Home", isOn: $store.dimWatchedOnHome)
                        cardDivider
                        toggleRow(icon: "moon.fill", color: .black, title: "AMOLED Pure Black", isOn: $store.amoledEnabled)
                        cardDivider
                        pickerRow(icon: "globe", color: .blue, title: "App Language", selection: $store.appLanguageRaw) {
                            ForEach(["System", "English", "Spanish", "French", "German", "Japanese", "Portuguese", "Arabic"], id: \.self) { lang in
                                Text(lang).tag(lang)
                            }
                        }
                        cardDivider
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                iconBadge("photo.fill", color: .mint)
                                Text("Custom Background Image URL")
                                    .font(.subheadline)
                                Spacer()
                                if !store.customBackgroundImageURL.isEmpty {
                                    Button("Clear") { store.customBackgroundImageURL = "" }
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(store.theme.accent)
                                }
                            }
                            TextField("https://... (optional backdrop)", text: $store.customBackgroundImageURL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                                .font(.caption)
                                .padding(10)
                                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    }

                    settingsCard(title: "Anime & Fillers", icon: "sparkles", iconColor: .orange) {
                        toggleRow(icon: "tag.fill", color: .orange, title: "Show Filler & Mixed Badges", isOn: $store.showFillerBadges)
                        cardDivider
                        toggleRow(icon: "eye.slash.fill", color: .red, title: "Hide Filler Episodes", isOn: $store.hideAnimeFillers)
                        cardDivider
                        toggleRow(icon: "forward.end.fill", color: .yellow, title: "Skip Filler in Up Next", isOn: $store.skipFillerEpisodes)
                        cardDivider
                        toggleRow(icon: "forward.end.fill", color: .pink, title: "Auto-Skip Pure Filler", isOn: $store.autoSkipFillers)
                    }

                    settingsCard(title: "Streams & Providers", icon: "bolt.horizontal.fill", iconColor: .yellow) {
                        toggleRow(icon: "bolt.fill", color: .yellow, title: "Prefer Cached Streams", isOn: $store.preferCachedStreams)
                        cardDivider
                        toggleRow(icon: "arrow.down.circle", color: .red, title: "Hide Low Quality (< 720p)", isOn: $store.hideLowQualityStreams)
                        cardDivider
                        toggleRow(icon: "4k.tv.fill", color: .blue, title: "Show Quality Badges (4K / DV / Atmos)", isOn: $store.showQualityBadges)
                        cardDivider
                        toggleRow(icon: "rectangle.3.group.fill", color: .teal, title: "Group Streams by Addon", isOn: $store.groupStreamsByAddon)
                        cardDivider
                        toggleRow(icon: "film.fill", color: .cyan, title: "Enable TMDB Metadata API", isOn: $store.tmdbEnabled)
                        cardDivider
                        toggleRow(icon: "star.square.fill", color: .yellow, title: "Enable IMDb / OMDb API", isOn: $store.imdbEnabled)
                        cardDivider
                        VStack(spacing: 8) {
                            HStack(spacing: 8) {
                                TextField("TMDB API Key (v3) or Read Access Token", text: $store.tmdbAPIKey)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.caption)
                                    .padding(10)
                                    .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                                Button {
                                    Task {
                                        isTestingTMDB = true
                                        let (ok, msg) = await MetadataProviderService.shared.testTMDBCredential(store.tmdbAPIKey)
                                        tmdbTestOK = ok
                                        tmdbTestStatus = msg
                                        isTestingTMDB = false
                                    }
                                } label: {
                                    if isTestingTMDB {
                                        ProgressView().controlSize(.small)
                                            .padding(.horizontal, 10)
                                    } else {
                                        Text("Test")
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 9)
                                    }
                                }
                                .background(store.theme.accent.opacity(0.22), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .foregroundStyle(.white)
                            }

                            if let tmdbTestStatus {
                                HStack(spacing: 6) {
                                    Image(systemName: tmdbTestOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                                        .foregroundStyle(tmdbTestOK ? .green : .orange)
                                    Text(tmdbTestStatus)
                                        .font(.caption2)
                                        .foregroundStyle(tmdbTestOK ? .green : .orange)
                                    Spacer()
                                }
                            }

                            TextField("IMDb / OMDb API Key", text: $store.imdbOmdbAPIKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.caption)
                                .padding(10)
                                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                            TextField("RPDB Poster Key (optional)", text: $store.rpdbAPIKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .font(.caption)
                                .padding(10)
                                .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)

                        cardDivider

                        NavigationLink {
                            IntegrationsSettingsView()
                        } label: {
                            navRow(icon: "puzzlepiece.extension.fill", color: .blue, title: "Integrations", detail: "TMDB, OMDb, WebDAV, Usenet")
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        NavigationLink {
                            TmdbGranularSettingsView()
                        } label: {
                            navRow(icon: "slider.horizontal.3", color: .cyan, title: "TMDB Enrichment", detail: store.tmdbLanguage)
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        NavigationLink {
                            MdbListSettingsView()
                        } label: {
                            navRow(icon: "chart.bar.fill", color: .purple, title: "MDBList Ratings", detail: store.mdbListEnabled ? "On" : "Off")
                        }
                        .buttonStyle(.plain)

                        cardDivider

                        NavigationLink {
                            DebridSettingsView()
                        } label: {
                            navRow(icon: "bolt.shield.fill", color: .orange, title: "Debrid & Cloud", detail: store.debridEnabled ? store.debridProviderRaw : "Off")
                        }
                        .buttonStyle(.plain)
                    }

                    settingsCard(title: "Player & Gestures", icon: "play.rectangle.fill", iconColor: .green) {
                        toggleRow(icon: "rectangle.inset.filled", color: .cyan, title: "Glass Backgrounds on Controls", isOn: $store.playerGlassControls)
                        cardDivider
                        toggleRow(icon: "sparkles.rectangle.stack", color: .cyan, title: "Adaptive Player Control Glass", isOn: $store.adaptivePlayerGlass)
                        cardDivider
                        toggleRow(icon: "gobackward.10", color: .blue, title: "Show Skip Buttons", isOn: $store.showSkipButtons)
                        if store.showSkipButtons {
                            cardDivider
                            pickerRow(icon: "forward.fill", color: .indigo, title: "Skip Step", selection: $store.seekStepSeconds) {
                                Text("5s").tag(5)
                                Text("10s").tag(10)
                                Text("15s").tag(15)
                                Text("30s").tag(30)
                            }
                        }
                        cardDivider
                        pickerRow(icon: "gauge.with.needle", color: .green, title: "Default Speed", selection: $store.defaultPlaybackSpeed) {
                            Text("1.0x").tag(1.0)
                            Text("1.25x").tag(1.25)
                            Text("1.5x").tag(1.5)
                            Text("2.0x").tag(2.0)
                        }
                        cardDivider
                        toggleRow(icon: "clock.fill", color: .teal, title: "Show End Time (ends at HH:mm)", isOn: $store.showEndTime)
                        cardDivider
                        toggleRow(icon: "textformat", color: .purple, title: "Show Title Logo in Player", isOn: $store.showTitleLogoInPlayer)
                        cardDivider
                        toggleRow(icon: "hand.draw.fill", color: .orange, title: "Swipe to Seek", isOn: $store.swipeToSeek)
                        cardDivider
                        toggleRow(icon: "film.stack.fill", color: .pink, title: "Seek Bar Thumbnails", isOn: $store.seekBarThumbnails)
                        cardDivider
                        toggleRow(icon: "circle.circle.fill", color: .cyan, title: "Scrubber Handle", isOn: $store.showScrubberHandle)
                        cardDivider
                        toggleRow(icon: "forward.frame.fill", color: .mint, title: "Auto-Play Next Episode", isOn: $store.autoPlayNextEpisode)
                        cardDivider
                        toggleRow(icon: "pip.enter", color: .blue, title: "Auto-Start Picture-in-Picture", isOn: $store.autoStartPiP)
                        cardDivider
                        pickerRow(icon: "eye.circle.fill", color: .amberOrOrange, title: "Eye Filter", selection: $store.eyeFilterRaw) {
                            ForEach(EyeFilterMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode.rawValue)
                            }
                        }
                        cardDivider
                        toggleRow(icon: "chart.bar.xaxis", color: .gray, title: "Stats for Nerds HUD", isOn: $store.showStatsForNerds)
                        cardDivider
                        NavigationLink {
                            PlayerAdvancedSettingsView()
                        } label: {
                            navRow(icon: "video.badge.checkmark", color: .blue, title: "iOS Video, Auto-Skip & External Player", detail: store.externalPlayerEnabled ? store.externalPlayerIdRaw : store.resizeModeRaw)
                        }
                        .buttonStyle(.plain)
                    }

                    settingsCard(title: "Audio & Night Mode", icon: "waveform", iconColor: .indigo) {
                        pickerRow(icon: "moon.stars.fill", color: .indigo, title: "Night Mode", selection: $store.nightModeRaw) {
                            ForEach(NightModeLevel.allCases) { level in
                                Text(level.rawValue).tag(level.rawValue)
                            }
                        }
                        cardDivider
                        sliderRow(
                            icon: "speaker.wave.2.circle",
                            color: .purple,
                            title: "Audio Sync Offset",
                            valueText: String(format: "%+.1fs", store.audioSyncOffset),
                            value: $store.audioSyncOffset,
                            range: -2.0...2.0,
                            step: 0.1
                        )
                    }

                    settingsCard(title: "Subtitles", icon: "captions.bubble.fill", iconColor: .teal) {
                        subtitleLivePreview
                            .padding(.horizontal, 14)
                            .padding(.top, 12)
                            .padding(.bottom, 6)

                        cardDivider
                        toggleRow(icon: "wand.and.rays", color: .teal, title: "Subtitle Auto-Sync", isOn: $store.subtitleAutoSync)
                        cardDivider
                        sliderRow(
                            icon: "textformat.size",
                            color: .cyan,
                            title: "Subtitle Size",
                            valueText: "\(Int(store.subtitleSize)) pt",
                            value: $store.subtitleSize,
                            range: 12...32,
                            step: 1
                        )
                        cardDivider
                        toggleRow(icon: "text.aligncenter", color: .blue, title: "Background Per Line", isOn: $store.subtitleBgPerLine)
                        cardDivider
                        sliderRow(
                            icon: "circle.lefthalf.filled",
                            color: .indigo,
                            title: "Background Opacity",
                            valueText: "\(Int(store.subtitleBgOpacity * 100))%",
                            value: $store.subtitleBgOpacity,
                            range: 0...1.0,
                            step: 0.05
                        )
                        cardDivider
                        toggleRow(icon: "shadow", color: .gray, title: "Subtitle Shadow", isOn: $store.subtitleShadow)
                        cardDivider
                        toggleRow(icon: "aqi.medium", color: .mint, title: "Outline Blur", isOn: $store.subtitleOutlineBlur)
                        cardDivider
                        NavigationLink {
                            SubtitleAdvancedSettingsView()
                        } label: {
                            navRow(icon: "captions.bubble", color: .teal, title: "Languages, SDH & Auto-Sync Tuning", detail: store.preferredSubtitleLanguage.uppercased())
                        }
                        .buttonStyle(.plain)
                    }

                    settingsCard(title: "Watch Progress & Privacy", icon: "lock.shield.fill", iconColor: .gray) {
                        sliderRow(
                            icon: "checkmark.circle.fill",
                            color: .green,
                            title: "Watched Threshold",
                            valueText: "\(Int(store.watchedThreshold * 100))%",
                            value: $store.watchedThreshold,
                            range: 0.80...0.99,
                            step: 0.01
                        )
                        cardDivider
                        toggleRow(icon: "hand.raised.fill", color: .red, title: "Private Viewing", isOn: $store.privateViewing)
                    }

                    settingsCard(title: "General, Downloads & Integrations", icon: "gearshape.2.fill", iconColor: .teal) {
                        toggleRow(icon: "bell.badge.fill", color: .red, title: "Episode Release Alerts", isOn: $store.episodeReleaseAlertsEnabled)
                        cardDivider
                        toggleRow(icon: "clock.arrow.trianglehead.counterclockwise.rotate.90", color: .blue, title: "Save Search History", isOn: $store.searchHistoryEnabled)
                        cardDivider
                        pickerRow(icon: "network.badge.shield.half.filled", color: .cyan, title: "DNS over HTTPS", selection: $store.dnsProviderRaw) {
                            ForEach(["System", "Cloudflare (1.1.1.1)", "Quad9 (9.9.9.9)", "AdGuard DNS"], id: \.self) { dns in
                                Text(dns).tag(dns)
                            }
                        }
                        cardDivider
                        NavigationLink {
                            DownloadsAndNetworkSettingsView()
                        } label: {
                            navRow(icon: "arrow.down.circle.fill", color: .green, title: "Downloads, P2P & Discord RPC", detail: store.discordRpcEnabled ? "RPC On" : store.preferredDownloadResolutionRaw)
                        }
                        .buttonStyle(.plain)
                        cardDivider
                        NavigationLink {
                            ActivityLogsSettingsView()
                        } label: {
                            navRow(icon: "doc.text.magnifyingglass", color: .orange, title: "Activity Logs", detail: "PiP / Audio / MPV")
                        }
                        .buttonStyle(.plain)
                        cardDivider
                        pickerRow(icon: "arrow.triangle.2.circlepath.circle.fill", color: .purple, title: "Update Channel", selection: $store.updateChannelRaw) {
                            ForEach(["Stable", "Beta", "Nightly"], id: \.self) { ch in
                                Text(ch).tag(ch)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, store.activeSession != nil ? 140 : 100)
            }
            .xoTrackScrollCollapse()
        }
        .navigationTitle("Settings")
        .sheet(isPresented: $showXperienceSheet) {
            XperienceConnectSheet().environmentObject(store)
        }
        .sheet(isPresented: $showAccountSheet) {
            NuvioAccountSheet().environmentObject(store)
        }
        .sheet(isPresented: $showBulkImportSheet) {
            BulkAddonImportSheet { count in
                backupStatusMessage = "Added \(count) addon(s)."
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showPasteJSONSheet) {
            PasteBackupJSONSheet { summary in
                backupStatusMessage = summary
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showBackupImporter) {
            JSONDocumentPicker { result in
                switch result {
                case .success(let url):
                    Task {
                        do {
                            let data = try Data(contentsOf: url)
                            backupStatusMessage = try await store.importNuvioBackup(data: data)
                        } catch {
                            backupStatusMessage = "Import failed: \(error.localizedDescription)"
                        }
                    }
                case .failure(let error):
                    backupStatusMessage = "Could not open file: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Eye-Candy Account Header Card

    private var accountHeroCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(store.theme.gradient)
                        .frame(width: 48, height: 48)
                    Image(systemName: store.accountSession != nil ? "person.crop.circle.badge.checkmark" : "person.crop.circle")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(store.accountSession?.email ?? "Nuvio Account")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(store.accountSession != nil ? "Connected to api.nuvio.tv" : "Sign in to sync addons, plugins & progress")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(1)
                }

                Spacer()

                Button {
                    showAccountSheet = true
                } label: {
                    Text(store.accountSession != nil ? "Manage" : "Sign In")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(.white, in: Capsule())
                }
            }

            HStack(spacing: 8) {
                statusPill(
                    icon: "puzzlepiece.extension.fill",
                    text: "\(store.addons.filter(\.enabled).count) Addons"
                )
                statusPill(
                    icon: "sparkles.tv.fill",
                    text: store.isXperienceConnected ? "Xperience On" : "Xperience Off"
                )
                if store.accountSession != nil {
                    Button {
                        Task { try? await store.syncNuvioAccount() }
                    } label: {
                        HStack(spacing: 4) {
                            if store.isSyncingAccount {
                                ProgressView().controlSize(.mini).tint(.white)
                            } else {
                                Image(systemName: "arrow.triangle.2.circlepath")
                            }
                            Text("Sync")
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(store.theme.accent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(store.theme.accent.opacity(0.18), in: Capsule())
                    }
                }
            }
        }
        .padding(16)
        .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 22)
    }

    private func statusPill(icon: String, text: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.caption2.weight(.medium))
        .foregroundStyle(.white.opacity(0.85))
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.10), in: Capsule())
    }

    // MARK: - Live Theme Swatch Bar

    private var themeSwatchBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("AURA THEME")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.55))
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(XOThemePreset.allCases) { preset in
                        let selected = store.theme == preset
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                store.theme = preset
                            }
                        } label: {
                            HStack(spacing: 7) {
                                Circle()
                                    .fill(preset.gradient)
                                    .frame(width: 16, height: 16)
                                    .overlay(
                                        Circle().strokeBorder(.white.opacity(selected ? 0.9 : 0.2), lineWidth: 1.5)
                                    )
                                Text(preset.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(selected ? 0.14 : 0.07), in: Capsule())
                            .overlay(
                                Capsule().strokeBorder(selected ? preset.accent : Color.white.opacity(0.14), lineWidth: selected ? 1.3 : 0.75)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }


    // MARK: - App Icon Picker

    private var appIconPickerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("APP ICON")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text(store.selectedAppIcon.displayName)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(store.theme.accent)
            }
            .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(AppIconOption.allCases) { option in
                        let isSelected = store.selectedAppIcon == option
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                                store.selectAppIcon(option)
                            }
                        } label: {
                            VStack(spacing: 6) {
                                ZStack(alignment: .topTrailing) {
                                    appIconPreview(for: option)
                                        .frame(width: 66, height: 66)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                .strokeBorder(
                                                    isSelected ? Color(hex: option.accentHex) : Color.white.opacity(0.14),
                                                    lineWidth: isSelected ? 2.2 : 1
                                                )
                                        )
                                        .shadow(
                                            color: isSelected ? Color(hex: option.accentHex).opacity(0.45) : .black.opacity(0.3),
                                            radius: isSelected ? 8 : 4,
                                            y: 3
                                        )

                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundStyle(.white, Color(hex: option.accentHex))
                                            .offset(x: 4, y: -4)
                                    }
                                }

                                VStack(spacing: 1) {
                                    Text(option.displayName)
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(option.subtitle)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.55))
                                        .lineLimit(1)
                                }
                            }
                            .frame(width: 78)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 4)
                            .background(
                                Color.white.opacity(isSelected ? 0.12 : 0.05),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.white.opacity(isSelected ? 0.24 : 0.10), lineWidth: 0.75)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 2)
            }

            if let status = store.appIconStatusMessage {
                Text(status)
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.68))
                    .padding(.horizontal, 4)
            }
        }
    }

    @ViewBuilder
    private func appIconPreview(for option: AppIconOption) -> some View {
        if let uiImage = AppIconPreviewCache.image(for: option.resourceName) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color(hex: 0x0A0C16)
                Image(systemName: "play.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: option.fallbackColors.map { Color(hex: $0) },
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
        }
    }

    // MARK: - Live Subtitle Preview

    private var subtitleLivePreview: some View {
        let parsedHex = UInt32(store.subtitleColorHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0xFFFFFF
        let fontDesign: Font.Design = {
            switch store.subtitleFontFamily {
            case "Rounded": return .rounded
            case "Serif": return .serif
            case "Monospaced": return .monospaced
            default: return .default
            }
        }()
        let shadowRadius: CGFloat = {
            if !store.subtitleShadow { return 0 }
            if store.subtitleOutlineStyle == "Heavy" { return 3.5 }
            if store.subtitleOutlineStyle == "Soft" { return 5.0 }
            return store.subtitleOutlineBlur ? 4.0 : 1.5
        }()

        return ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x1A1D26), Color(hex: 0x0D0F14)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(height: 78)

            Text("The future belongs to those who believe.")
                .font(.system(
                    size: min(max(store.subtitleSize * 0.72, 11), 22),
                    weight: store.subtitleBold ? .bold : .medium,
                    design: fontDesign
                ))
                .foregroundStyle(Color(hex: parsedHex))
                .multilineTextAlignment(.center)
                .padding(.horizontal, store.subtitleBgPerLine ? 10 : 14)
                .padding(.vertical, 4)
                .background(
                    Color.black.opacity(store.subtitleBgOpacity),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .shadow(color: store.subtitleShadow ? .black.opacity(0.9) : .clear, radius: shadowRadius, y: 1)
                .padding(.bottom, max(8, min(28, store.subtitleBottomOffset * 0.35)))
        }
    }

    // MARK: - Reusable Glass Card & Row Builders

    private func settingsCard<Content: View>(
        title: String,
        icon: String,
        iconColor: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isExpanded = expandedSections.contains(title)
        return VStack(spacing: 0) {
            Button {
                XOHaptics.selection()
                withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                    if isExpanded {
                        _ = expandedSections.remove(title)
                    } else {
                        _ = expandedSections.insert(title)
                    }
                }
            } label: {
                HStack(spacing: 12) {
                    iconBadge(icon, color: iconColor)
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white.opacity(0.45))
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 13)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                Divider()
                    .overlay(Color.white.opacity(0.08))
                    .padding(.horizontal, 14)

                VStack(spacing: 0) {
                    content()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 18)
    }

    private var cardDivider: some View {
        Divider()
            .overlay(Color.white.opacity(0.08))
            .padding(.leading, 48)
    }

    private func iconBadge(_ systemName: String, color: Color) -> some View {
        Image(systemName: systemName)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background(color.opacity(0.85), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private func navRow(
        icon: String,
        color: Color,
        title: String,
        detail: String,
        detailColor: Color = .secondary
    ) -> some View {
        HStack(spacing: 12) {
            iconBadge(icon, color: color)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.white)
            Spacer()
            Text(detail)
                .font(.caption)
                .foregroundStyle(detailColor)
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.4))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    private func toggleRow(icon: String, color: Color, title: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 12) {
                iconBadge(icon, color: color)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.white)
            }
        }
        .tint(store.theme.accent)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private func pickerRow<SelectionValue: Hashable, Content: View>(
        icon: String,
        color: Color,
        title: String,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(spacing: 12) {
            iconBadge(icon, color: color)
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.white)
            Spacer()
            Picker(title, selection: selection) {
                content()
            }
            .labelsHidden()
            .tint(.white.opacity(0.85))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private func sliderRow(
        icon: String,
        color: Color,
        title: String,
        valueText: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 12) {
                iconBadge(icon, color: color)
                Text(title)
                    .font(.subheadline)
                    .foregroundStyle(.white)
                Spacer()
                Text(valueText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: range, step: step)
                .tint(store.theme.accent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

private enum AppIconPreviewCache {
    private static var cache: [String: UIImage] = [:]

    static func image(for resourceName: String) -> UIImage? {
        if let cached = cache[resourceName] {
            return cached
        }
        // Prefer pre-sized @2x/@3x bundle icons to avoid decoding 1024x1024 PNGs on the main thread.
        let candidates = ["\(resourceName)@3x", "\(resourceName)@2x", resourceName]
        var loaded: UIImage?
        for name in candidates {
            if let img = UIImage(named: name) {
                loaded = img
                break
            }
            if let url = Bundle.main.url(forResource: name, withExtension: "png"),
               let img = UIImage(contentsOfFile: url.path) {
                loaded = img
                break
            }
        }
        guard let source = loaded else { return nil }
        let maxSide: CGFloat = 198
        let size = source.size
        let result: UIImage
        if size.width > maxSide || size.height > maxSide {
            let scale = min(maxSide / max(size.width, 1), maxSide / max(size.height, 1))
            let target = CGSize(width: max(1, (size.width * scale).rounded()), height: max(1, (size.height * scale).rounded()))
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            result = UIGraphicsImageRenderer(size: target, format: format).image { _ in
                source.draw(in: CGRect(origin: .zero, size: target))
            }
        } else {
            result = source
        }
        cache[resourceName] = result
        return result
    }
}

private extension Color {
    static var amberOrOrange: Color { .orange }
}


// MARK: - Nuvio Enhanced Granular Sub-Screens

struct TmdbGranularSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @State private var revealKey: Bool = false
    @State private var isTesting: Bool = false
    @State private var testResult: String?
    @State private var testOK: Bool = false

    var body: some View {
        Form {
            Section("TMDB Enrichment") {
                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Enable TMDB Enrichment", isOn: $store.tmdbEnabled)
                    Text("Use TMDB as a metadata source to enhance addon data")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Personal API key")
                        .font(.subheadline.weight(.medium))
                    Text("Use your own TMDB API key (v3) or Read Access Token (v4).")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Group {
                            if revealKey {
                                TextField("API key or Read Access Token", text: $store.tmdbAPIKey)
                            } else {
                                SecureField("API key or Read Access Token", text: $store.tmdbAPIKey)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                        Button {
                            revealKey.toggle()
                        } label: {
                            Image(systemName: revealKey ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)

                        Button {
                            Task {
                                isTesting = true
                                let (ok, msg) = await MetadataProviderService.shared.testTMDBCredential(store.tmdbAPIKey)
                                testOK = ok
                                testResult = msg
                                isTesting = false
                            }
                        } label: {
                            if isTesting {
                                ProgressView().controlSize(.small)
                            } else {
                                Text("Test")
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .buttonStyle(.bordered)
                    }

                    if let testResult {
                        Label(testResult, systemImage: testOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(testOK ? .green : .orange)
                    }
                }
            }

            Section("Localization") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Language")
                        .font(.subheadline.weight(.medium))
                    Text("TMDB metadata language for title, logo, and enabled fields")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField("Language code (e.g. en, en-US)", text: $store.tmdbLanguage)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                VStack(alignment: .leading, spacing: 4) {
                    Toggle("Original language", isOn: $store.tmdbOriginalLanguage)
                    Text("Show titles, title logos, posters, and backdrops in their original language. Falls back to the language above when unavailable.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Modules") {
                moduleToggle("Trailers", subtitle: "Trailer candidates from TMDB videos for the detail trailer section", isOn: $store.tmdbUseTrailers)
                moduleToggle("Artwork", subtitle: "Logo and backdrop images from TMDB", isOn: $store.tmdbUseArtwork)
                moduleToggle("Basic Info", subtitle: "Description, genres, and rating from TMDB", isOn: $store.tmdbUseDetails)
                moduleToggle("Details", subtitle: "Runtime, status, country, and language from TMDB", isOn: $store.tmdbUseDetails)
                moduleToggle("Credits", subtitle: "Cast with photos, director, and writer from TMDB", isOn: $store.tmdbUseCredits)
                moduleToggle("Productions", subtitle: "Production companies from TMDB", isOn: $store.tmdbUseProductions)
                moduleToggle("Networks", subtitle: "Networks with logos from TMDB", isOn: $store.tmdbUseNetworks)
                moduleToggle("Episodes", subtitle: "Episode titles, overviews, thumbnails, and runtime from TMDB", isOn: $store.tmdbUseEpisodes)
                moduleToggle("Episode ratings", subtitle: "Try IMDb ratings from OMDb on episode cards, falls back to TMDB", isOn: $store.tmdbUseEpisodeRatings)
                moduleToggle("Season posters", subtitle: "Use TMDB season posters in the metadata screen season selector for series.", isOn: $store.tmdbUseSeasonPosters)
                moduleToggle("More Like This", subtitle: "TMDB recommendation backdrops on detail page", isOn: $store.tmdbUseMoreLikeThis)
                moduleToggle("Collections", subtitle: "TMDB movie collections in release order", isOn: $store.tmdbUseCollections)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("TMDB Enrichment")
    }

    private func moduleToggle(_ title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle(title, isOn: isOn)
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

struct IntegrationsSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Integrations") {
                NavigationLink {
                    ConnectedServicesSettingsView()
                } label: {
                    integrationRow(icon: "cloud.fill", color: .blue, title: "Connected Services", subtitle: "Connect accounts for links and library access")
                }

                NavigationLink {
                    UsenetSettingsView()
                } label: {
                    integrationRow(icon: "newspaper.fill", color: .blue, title: "Usenet", subtitle: "Providers, indexers, playback and diagnostics")
                }

                NavigationLink {
                    WebDAVSettingsView()
                } label: {
                    integrationRow(icon: "folder.fill", color: .blue, title: "WebDAV", subtitle: "Show files from WebDAV servers, such as debrid or NzbDAV, in the Cloud library")
                }

                NavigationLink {
                    TmdbGranularSettingsView()
                } label: {
                    integrationRow(icon: "film.fill", color: .teal, title: "TMDB Enrichment", subtitle: "Metadata enrichment controls")
                }

                NavigationLink {
                    MdbListSettingsView()
                } label: {
                    integrationRow(icon: "m.square.fill", color: .blue, title: "MDBList Ratings", subtitle: "External ratings providers")
                }

                NavigationLink {
                    OMDbSettingsView()
                } label: {
                    integrationRow(icon: "film.stack.fill", color: .blue, title: "OMDb Ratings", subtitle: "Personal API key for accurate IMDb episode ratings")
                }

                NavigationLink {
                    LiveTVView()
                } label: {
                    integrationRow(icon: "tv.fill", color: .blue, title: "Live TV", subtitle: "Add M3U playlists for live channels.")
                }

                NavigationLink {
                    WebSourcesView()
                } label: {
                    integrationRow(icon: "globe", color: .cyan, title: "Web Sources", subtitle: "Browse sites & auto-capture .m3u8 / .mp4 streams.")
                }

                NavigationLink {
                    DiscordSettingsView()
                } label: {
                    integrationRow(icon: "bubble.left.and.bubble.right.fill", color: .indigo, title: "Discord", subtitle: "Discord Rich Presence & profile activity")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Integrations")
    }

    private func integrationRow(icon: String, color: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 34, height: 34)
                .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 4)
    }
}

struct ConnectedServicesSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Accounts") {
                Toggle("Trakt Sync", isOn: $store.traktEnabled)
                Toggle("Simkl Sync", isOn: $store.simklEnabled)
                Toggle("AniList Sync", isOn: $store.aniListEnabled)
            }
            Section("Debrid & Cloud") {
                NavigationLink("Debrid Provider (\(store.debridProviderRaw))") {
                    DebridSettingsView()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Connected Services")
    }
}

struct UsenetSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Usenet Provider") {
                Toggle("Enable Usenet", isOn: $store.usenetEnabled)
                TextField("Server / SABnzbd / NZBGet URL", text: $store.usenetProviderURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("API Key", text: $store.usenetAPIKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Indexer URLs (comma-separated)", text: $store.usenetIndexers)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Usenet")
    }
}

struct WebDAVSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("WebDAV Server") {
                Toggle("Enable WebDAV", isOn: $store.webdavEnabled)
                TextField("WebDAV URL (e.g. Debrid / NzbDAV)", text: $store.webdavURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Username", text: $store.webdavUsername)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                SecureField("Password", text: $store.webdavPassword)
                Toggle("Show in Cloud Library", isOn: $store.cloudLibraryEnabled)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("WebDAV")
    }
}

struct OMDbSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("OMDb Ratings") {
                Toggle("Enable OMDb Ratings", isOn: $store.imdbEnabled)
                SecureField("Personal OMDb API Key", text: $store.imdbOmdbAPIKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("OMDb Ratings")
    }
}

struct DiscordSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Discord Rich Presence") {
                Toggle("Enable Discord RPC", isOn: $store.discordRpcEnabled)
                Toggle("Show Title as Activity Name", isOn: $store.discordRpcShowTitle)
                Toggle("Show Poster Artwork", isOn: $store.discordRpcShowPoster)
                Toggle("Hide When Paused", isOn: $store.discordRpcHideOnPause)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Discord")
    }
}

struct MdbListSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("MDBList Integration") {
                Toggle("Enable MDBList Ratings", isOn: $store.mdbListEnabled)
                SecureField("MDBList API Key", text: $store.mdbListAPIKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            }
            Section("Rating Sources") {
                Toggle("IMDb", isOn: $store.mdbUseImdb)
                Toggle("Rotten Tomatoes", isOn: $store.mdbUseTomatoes)
                Toggle("Metacritic", isOn: $store.mdbUseMetacritic)
                Toggle("Trakt", isOn: $store.mdbUseTrakt)
                Toggle("Letterboxd", isOn: $store.mdbUseLetterboxd)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("MDBList Ratings")
    }
}

struct DebridSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Debrid Provider") {
                Toggle("Enable Debrid", isOn: $store.debridEnabled)
                Picker("Provider", selection: $store.debridProviderRaw) {
                    Text("Real-Debrid").tag("Real-Debrid")
                    Text("AllDebrid").tag("AllDebrid")
                    Text("Premiumize").tag("Premiumize")
                    Text("TorBox").tag("TorBox")
                }
                SecureField("Debrid API Key", text: $store.debridAPIKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Toggle("Sync Cloud Library", isOn: $store.cloudLibraryEnabled)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Debrid & Cloud")
    }
}

struct PlayerAdvancedSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Interface & Gestures") {
                Toggle("Pause Overlay", isOn: $store.pauseOverlayEnabled)
                Toggle("Show Parental Guide", isOn: $store.showParentalGuide)
                Toggle("Docked Mini Player", isOn: $store.miniPlayerEnabled)
                Toggle("Touch Gestures", isOn: $store.touchGesturesEnabled)
                Toggle("Hold to Speed Up", isOn: $store.holdToSpeedEnabled)
                if store.holdToSpeedEnabled {
                    Picker("Hold Speed", selection: $store.holdToSpeedValue) {
                        Text("1.5x").tag(1.5)
                        Text("2.0x").tag(2.0)
                        Text("2.5x").tag(2.5)
                        Text("3.0x").tag(3.0)
                    }
                }
                Toggle("Movie Recommendations on End", isOn: $store.movieRecommendationsEnabled)
                Toggle("Auto-Show Subtitles on Rewind", isOn: $store.autoShowSubtitlesOnRewind)
                Toggle("Auto-Show Subtitles on Mute", isOn: $store.autoShowSubtitlesOnMute)
            }

            Section("iOS Video Output & HDR") {
                Picker("Video Resize Mode", selection: $store.resizeModeRaw) {
                    Text("Fit").tag("Fit")
                    Text("Fill").tag("Fill")
                    Text("Zoom").tag("Zoom")
                }
                Toggle("Extended Dynamic Range (HDR)", isOn: $store.iosExtendedDynamicRange)
                Picker("Tone Mapping", selection: $store.iosToneMappingRaw) {
                    Text("Auto").tag("Auto")
                    Text("BT.2390").tag("BT.2390")
                    Text("Reinhard").tag("Reinhard")
                    Text("Clip").tag("Clip")
                }
                Toggle("Hardware Decoding", isOn: $store.iosHardwareDecoding)
                Toggle("Deband Filter", isOn: $store.iosDebandEnabled)
                Toggle("Frame Interpolation", isOn: $store.iosInterpolationEnabled)
                Picker("Anime Motion Smoothing", selection: $store.animeMotionSmoothingRaw) {
                    Text("Off").tag("Off")
                    Text("Auto").tag("Auto")
                    Text("Crisp (Oversample)").tag("Crisp")
                    Text("Smooth (Mitchell)").tag("Smooth")
                }
                Picker("Live-Action Smoothing", selection: $store.liveActionMotionSmoothingRaw) {
                    Text("Off").tag("Off")
                    Text("Subtle (Oversample)").tag("Subtle")
                    Text("Natural (Catmull-Rom)").tag("Natural")
                    Text("Fluid (Mitchell)").tag("Fluid")
                }
            }

            Section("Auto-Skip & Next Episode") {
                Toggle("Skip Intro", isOn: $store.skipIntroEnabled)
                Toggle("Auto-Skip Movie Credits", isOn: $store.autoSkipMovieCredits)
                Toggle("Auto-Skip Post-Credits", isOn: $store.autoSkipPostCredits)
                Toggle("AnimeSkip Integration", isOn: $store.animeSkipEnabled)
                TextField("IntroDB API Key (optional)", text: $store.introDbApiKey)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Up Next Threshold")
                        Spacer()
                        Text("\(Int(store.nextEpisodeThresholdPercent * 100))%")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $store.nextEpisodeThresholdPercent, in: 0.80...0.98, step: 0.01)
                }
                Toggle("Preload Next Episode Sources", isOn: $store.preloadNextEpisodeSources)
            }

            Section("External Player") {
                Toggle("Use External Player", isOn: $store.externalPlayerEnabled)
                if store.externalPlayerEnabled {
                    Picker("External App", selection: $store.externalPlayerIdRaw) {
                        Text("Infuse").tag("Infuse")
                        Text("VLC").tag("VLC")
                        Text("Outplayer").tag("Outplayer")
                        Text("VidHub").tag("VidHub")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Advanced Playback")
    }
}

struct SubtitleAdvancedSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Live Preview") {
                let parsedHex = UInt32(store.subtitleColorHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0xFFFFFF
                let fontDesign: Font.Design = {
                    switch store.subtitleFontFamily {
                    case "Rounded": return .rounded
                    case "Serif": return .serif
                    case "Monospaced": return .monospaced
                    default: return .default
                    }
                }()
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0x1E222E), Color(hex: 0x0B0D12)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(height: 92)
                    Text("We're gonna need a bigger boat.")
                        .font(.system(
                            size: min(max(store.subtitleSize * 0.78, 12), 24),
                            weight: store.subtitleBold ? .bold : .medium,
                            design: fontDesign
                        ))
                        .foregroundStyle(Color(hex: parsedHex))
                        .padding(.horizontal, store.subtitleBgPerLine ? 10 : 14)
                        .padding(.vertical, 4)
                        .background(
                            Color.black.opacity(store.subtitleBgOpacity),
                            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                        )
                        .shadow(
                            color: store.subtitleShadow ? .black.opacity(0.92) : .clear,
                            radius: store.subtitleOutlineStyle == "Soft" ? 5 : (store.subtitleOutlineBlur ? 4 : 1.5),
                            y: 1
                        )
                        .padding(.bottom, max(8, min(36, store.subtitleBottomOffset * 0.45)))
                }
                .padding(.vertical, 4)
            }

            Section("Typography & Placement") {
                Picker("Font Family", selection: $store.subtitleFontFamily) {
                    Text("System").tag("System")
                    Text("Rounded").tag("Rounded")
                    Text("Serif").tag("Serif")
                    Text("Monospaced").tag("Monospaced")
                }
                Picker("Outline Style", selection: $store.subtitleOutlineStyle) {
                    Text("Classic").tag("Classic")
                    Text("Soft").tag("Soft")
                    Text("Heavy").tag("Heavy")
                }
                Picker("Text Color", selection: $store.subtitleColorHex) {
                    Text("White").tag("#FFFFFF")
                    Text("Yellow").tag("#FFD60A")
                    Text("Cyan").tag("#64D2FF")
                    Text("Light Gray").tag("#D1D1D6")
                }
                Toggle("Bold Subtitle Text", isOn: $store.subtitleBold)
                Toggle(isOn: $store.adaptiveSubtitleContrast) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Adaptive Night Contrast")
                        Text("Softens pure-white subtitles to warm gray late at night or in Night Mode.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Bottom Offset")
                        Spacer()
                        Text("\(Int(store.subtitleBottomOffset)) pt")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $store.subtitleBottomOffset, in: 0...64, step: 4)
                }
            }

            Section("Filtering & Languages") {
                TextField("Preferred Audio (e.g. eng, jpn)", text: $store.preferredAudioLanguage)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                TextField("Preferred Subtitle (e.g. eng)", text: $store.preferredSubtitleLanguage)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Toggle("Strip SDH / Hearing Impaired Tags", isOn: $store.subtitleStripSDH)
                Toggle("Prefer Forced Subtitles", isOn: $store.subtitleUseForced)
                Toggle(isOn: $store.autoOriginalAudioByCountry) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Auto-Switch Audio by Country")
                        Text("Uses Japanese for anime, Korean for K-dramas, and native audio for foreign films.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Toggle("Dual-Subtitle Mode (Top + Bottom)", isOn: $store.dualSubtitlesEnabled)
                if store.dualSubtitlesEnabled {
                    TextField("Secondary Subtitle (e.g. eng, jpn)", text: $store.secondarySubtitleLanguage)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                Toggle("Show Only Preferred Languages", isOn: $store.subtitleShowOnlyPreferred)
            }

            Section("Auto-Sync Tuning") {
                Toggle("Aggressive Sync Mode", isOn: $store.subtitleAutoSyncAggressive)
                Stepper("Tolerance: \(store.subtitleAutoSyncToleranceMs) ms", value: $store.subtitleAutoSyncToleranceMs, in: 50...1000, step: 50)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Subtitle Tuning")
    }
}

struct DownloadsAndNetworkSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Downloads") {
                Toggle("Show Download Button", isOn: $store.showDownloadButton)
                Toggle("Allow Mobile Data Downloads", isOn: $store.allowMobileDataDownloads)
                Picker("Preferred Resolution", selection: $store.preferredDownloadResolutionRaw) {
                    Text("Original").tag("Original")
                    Text("1080p").tag("1080p")
                    Text("720p").tag("720p")
                }
            }

            Section("P2P & Torrent") {
                Toggle("Enable P2P Streaming", isOn: $store.p2pEnabled)
                Toggle("Hide Torrent Stats", isOn: $store.hideTorrentStats)
            }

            Section("Discord Rich Presence") {
                Toggle("Enable Discord RPC", isOn: $store.discordRpcEnabled)
                Toggle("Show Title as Activity Name", isOn: $store.discordRpcShowTitle)
                Toggle("Show Poster Artwork", isOn: $store.discordRpcShowPoster)
                Toggle("Hide When Paused", isOn: $store.discordRpcHideOnPause)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Downloads & RPC")
    }
}


// MARK: - Activity Logs Viewer

struct ActivityLogsSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @State private var entries: [InAppLogEntry] = InAppLogBridge.shared.snapshot()
    @State private var selectedFilter: LogFilter = .all
    @State private var copiedFeedback = false

    enum LogFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case pip = "PiP"
        case audio = "Audio"
        case mpv = "MPV"
        case issues = "Warn/Err"
        var id: String { rawValue }
    }

    private var filteredEntries: [InAppLogEntry] {
        let reversed = entries.reversed()
        switch selectedFilter {
        case .all:
            return Array(reversed)
        case .pip:
            return reversed.filter { $0.tag.localizedCaseInsensitiveContains("PiP") || $0.message.localizedCaseInsensitiveContains("pip") || $0.tag.localizedCaseInsensitiveContains("BG") }
        case .audio:
            return reversed.filter { $0.tag.localizedCaseInsensitiveContains("Audio") || $0.message.localizedCaseInsensitiveContains("audio") || $0.message.localizedCaseInsensitiveContains("session") }
        case .mpv:
            return reversed.filter { $0.tag.localizedCaseInsensitiveContains("MPV") }
        case .issues:
            return reversed.filter { $0.level == "WARN" || $0.level == "ERROR" || $0.level == "FATAL" }
        }
    }

    private var exportedText: String {
        let items = filteredEntries.reversed()
        return items.map(\.formattedLine).joined(separator: "\n")
    }

    var body: some View {
        VStack(spacing: 10) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(LogFilter.allCases) { filter in
                        Button {
                            selectedFilter = filter
                        } label: {
                            Text(filter.rawValue)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(selectedFilter == filter ? Color.black : .white.opacity(0.85))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    selectedFilter == filter ? store.theme.accent : Color.white.opacity(0.12),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .padding(.top, 8)

            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = exportedText
                    copiedFeedback = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copiedFeedback = false
                    }
                } label: {
                    Label(copiedFeedback ? "Copied" : "Copy", systemImage: copiedFeedback ? "checkmark" : "doc.on.doc")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(store.theme.accent)
                .disabled(filteredEntries.isEmpty)

                if !filteredEntries.isEmpty {
                    ShareLink(item: exportedText) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                }

                Spacer()

                Button {
                    entries = InAppLogBridge.shared.snapshot()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .tint(.white)

                Button(role: .destructive) {
                    InAppLogBridge.shared.clear()
                    entries = []
                } label: {
                    Text("Clear")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .disabled(entries.isEmpty)
            }
            .padding(.horizontal, 16)

            if filteredEntries.isEmpty {
                Spacer()
                Text("No logs captured yet. Play a video or test PiP/background mode, then come back here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Spacer()
            } else {
                List(filteredEntries) { entry in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(entry.level)
                                .font(.caption2.weight(.bold).monospaced())
                                .foregroundStyle(levelColor(entry.level))
                            Text(entry.tag)
                                .font(.caption2.weight(.semibold).monospaced())
                                .foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text(InAppLogBridge.timestampString(entry.timestamp))
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        Text(entry.message)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.white.opacity(0.92))
                            .textSelection(.enabled)
                    }
                    .listRowBackground(Color.white.opacity(0.05))
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Activity Logs")
        .onAppear {
            entries = InAppLogBridge.shared.snapshot()
        }
        .onReceive(NotificationCenter.default.publisher(for: InAppLogBridge.didUpdateNotification).receive(on: DispatchQueue.main)) { _ in
            entries = InAppLogBridge.shared.snapshot()
        }
    }

    private func levelColor(_ level: String) -> Color {
        switch level {
        case "ERROR", "FATAL": return .red
        case "WARN": return .orange
        default: return .green
        }
    }
}
