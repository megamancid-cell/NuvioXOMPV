import SwiftUI

struct LayoutSettingsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL
            )

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    // Home Hero Visual Preview Selector
                    sectionBlock(title: "HOME HERO") {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Hero Display Mode")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)

                            HStack(spacing: 10) {
                                heroPreviewOption(mode: .off, subtitle: "Catalogs first")
                                heroPreviewOption(mode: .card, subtitle: "Rounded card")
                                heroPreviewOption(mode: .fullBleed, subtitle: "Edge-to-edge")
                            }
                        }
                        .padding(14)
                    }

                    // Main Layout Card
                    VStack(spacing: 0) {
                        NavigationLink {
                            CollectionsSettingsSubView()
                        } label: {
                            layoutNavRow(
                                title: "Collections",
                                subtitle: "Create custom catalog groupings with folders shown on Home."
                            )
                        }
                        .buttonStyle(.plain)

                        rowDivider

                        NavigationLink {
                            ContinueWatchingSettingsSubView()
                        } label: {
                            layoutNavRow(
                                title: "Continue Watching",
                                subtitle: "Settings for the Continue Watching section."
                            )
                        }
                        .buttonStyle(.plain)

                        rowDivider

                        NavigationLink {
                            PosterCardStyleSubView()
                        } label: {
                            layoutNavRow(
                                title: "Poster Card Style",
                                subtitle: "Tune card width (\(Int(store.posterCardWidth))pt) and corner radius (\(Int(store.posterCornerRadius))pt)."
                            )
                        }
                        .buttonStyle(.plain)

                        rowDivider

                        Toggle(isOn: $store.dynamicBackgroundEnabled) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Dynamic background color")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                Text("Tint the home screen with a soft gradient built from the featured artwork's colours.")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                        }
                        .tint(store.theme.accent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        rowDivider

                        Toggle(isOn: $store.accentUnderlineEnabled) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Catalog accent underline")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                Text("Show a small accent-colored bar under each catalog title on the home screen, matching your theme.")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                        }
                        .tint(store.theme.accent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        rowDivider

                        Toggle(isOn: $store.amoledEnabled) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("AMOLED Pure Black")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                Text("Use true #000000 black behind the Aura glow on OLED iPhones.")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                        }
                        .tint(store.theme.accent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)

                        rowDivider

                        Toggle(isOn: $store.navBarGlowEnabled) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Navigation Bar Glow")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                Text("Highlight the active tab with a subtle accent glow.")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                        }
                        .tint(store.theme.accent)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                    }
                    .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 20)

                    // SMART HOME
                    sectionBlock(title: "HOME ALGORITHM") {
                        NavigationLink {
                            SmartHomeSettingsSubView()
                        } label: {
                            layoutNavRow(
                                title: "Smart Home",
                                subtitle: "Personalize rows from history, ratings, season & time of day."
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // STREAMS
                    sectionBlock(title: "STREAMS") {
                        NavigationLink {
                            StreamsSettingsSubView()
                        } label: {
                            layoutNavRow(
                                title: "Streams",
                                subtitle: "Stream result display and badge URL rules."
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // DETAIL PAGE
                    sectionBlock(title: "DETAIL PAGE") {
                        NavigationLink {
                            DetailPageSettingsSubView()
                        } label: {
                            layoutNavRow(
                                title: "Detail Page",
                                subtitle: "Settings for the detail and episode screens."
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    // Navigation Bar -> Liquid Glass tab bar with visual previews
                    sectionBlock(title: "NAVIGATION BAR") {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text("Liquid Glass tab bar")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Text(store.tabBarModeRaw)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(store.theme.accent)
                            }

                            HStack(spacing: 10) {
                                tabBarPreviewCard(mode: "Morphed", subtitle: "Collapses on scroll")
                                tabBarPreviewCard(mode: "Floating", subtitle: "Floating capsule")
                                tabBarPreviewCard(mode: "Docked", subtitle: "Edge-to-edge")
                            }
                        }
                        .padding(14)
                    }

                    // Launch Splash Theme
                    sectionBlock(title: "INTRO CARD THEME") {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Choose the launch splash animation when opening NuvioXO.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.65))
                            HStack(spacing: 8) {
                                ForEach(["Obsidian Glass", "Cinema Curtain", "Minimal", "Instant"], id: \.self) { themeName in
                                    let selected = store.introSplashTheme == themeName
                                    Button {
                                        store.introSplashTheme = themeName
                                    } label: {
                                        Text(themeName)
                                            .font(.caption2.weight(.semibold))
                                            .foregroundStyle(selected ? .black : .white)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                            .background(selected ? store.theme.accent : Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(14)
                    }

                    // Live Header & Glass Preview
                    sectionBlock(title: "LIVE HEADER & GLASS PREVIEW") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 8) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Trending Tonight")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                    if store.accentUnderlineEnabled {
                                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                                            .fill(store.theme.accent)
                                            .frame(width: 28, height: 2.5)
                                    }
                                }
                                Spacer()
                                HStack(spacing: 3) {
                                    Text("See All")
                                        .font(.caption2.weight(.semibold))
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 8, weight: .bold))
                                }
                                .foregroundStyle(.white.opacity(0.9))
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.10), in: Capsule())
                                .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
                            }

                            HStack(spacing: 8) {
                                ForEach(0..<3, id: \.self) { idx in
                                    RoundedRectangle(cornerRadius: CGFloat(store.posterCornerRadius), style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [
                                                    store.theme.accent.opacity(idx == 0 ? 0.65 : 0.35),
                                                    Color.white.opacity(0.08)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .frame(height: 62)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: CGFloat(store.posterCornerRadius), style: .continuous)
                                                .strokeBorder(
                                                    store.cardDepthStyleRaw == "Glass"
                                                        ? Color.white.opacity(0.28)
                                                        : Color.white.opacity(0.10),
                                                    lineWidth: store.cardDepthStyleRaw == "Glass" ? 1 : 0.5
                                                )
                                        )
                                }
                            }
                        }
                        .padding(14)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, store.activeSession != nil ? 140 : 100)
            }
            .xoTrackScrollCollapse()
        }
        .navigationTitle("Layout")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func heroPreviewOption(mode: HeroDisplayMode, subtitle: String) -> some View {
        let selected = store.heroMode == mode
        return Button {
            store.heroMode = mode
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                        .frame(height: 58)

                    VStack(spacing: 4) {
                        if mode == .off {
                            HStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.25)).frame(width: 18, height: 24)
                                RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.25)).frame(width: 18, height: 24)
                                RoundedRectangle(cornerRadius: 3).fill(Color.white.opacity(0.25)).frame(width: 18, height: 24)
                            }
                        } else if mode == .card {
                            RoundedRectangle(cornerRadius: 6).fill(store.theme.accent.opacity(0.45)).frame(width: 58, height: 32)
                            HStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.2)).frame(width: 16, height: 10)
                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.2)).frame(width: 16, height: 10)
                            }
                        } else {
                            RoundedRectangle(cornerRadius: 4).fill(store.theme.accent.opacity(0.55)).frame(maxWidth: .infinity).frame(height: 38)
                            HStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.2)).frame(width: 18, height: 10)
                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.2)).frame(width: 18, height: 10)
                            }
                        }
                    }
                    .padding(6)

                    if selected {
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption)
                                    .foregroundStyle(.blue)
                            }
                            Spacer()
                        }
                        .padding(5)
                    }
                }

                VStack(spacing: 2) {
                    Text(mode.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selected ? .blue : .white)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(selected ? Color.blue.opacity(0.14) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? Color.blue : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func tabBarPreviewCard(mode: String, subtitle: String) -> some View {
        let selected = store.tabBarModeRaw == mode
        return Button {
            store.tabBarModeRaw = mode
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                        .frame(height: 52)

                    if mode == "Morphed" {
                        HStack {
                            Capsule().fill(Color.blue.opacity(0.65)).frame(width: 34, height: 12)
                            Spacer()
                            Circle().fill(Color.white.opacity(0.35)).frame(width: 12, height: 12)
                        }
                        .padding(6)
                    } else if mode == "Floating" {
                        Capsule()
                            .fill(Color.white.opacity(0.30))
                            .frame(height: 14)
                            .padding(.horizontal, 8)
                            .padding(.bottom, 6)
                    } else {
                        Rectangle()
                            .fill(Color.white.opacity(0.30))
                            .frame(height: 14)
                    }
                }

                VStack(spacing: 2) {
                    Text(mode)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(selected ? .blue : .white)
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(8)
            .background(selected ? Color.blue.opacity(0.14) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(selected ? Color.blue : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func sectionBlock<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.58))
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                content()
            }
            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 20)
        }
    }

    private func layoutNavRow(title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.62))
                    .multilineTextAlignment(.leading)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white.opacity(0.4))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private var rowDivider: some View {
        Divider()
            .overlay(Color.white.opacity(0.08))
            .padding(.horizontal, 16)
    }
}

// MARK: - Detail Page Settings (Full NuvioEnhanced Parity with Visual Previews)

struct DetailPageSettingsSubView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        ZStack {
            AuraBackgroundView(
                theme: store.theme,
                enabled: store.dynamicBackgroundEnabled,
                customImageURL: store.customBackgroundImageURL
            )

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    Text("APPEARANCE")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.58))
                        .padding(.horizontal, 4)

                    VStack(alignment: .leading, spacing: 0) {
                        // Background Mode
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Background Mode")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("Choose how artwork appears behind metadata pages.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.62))

                            HStack(spacing: 8) {
                                ForEach(["Normal", "Cinematic", "Dominant Color"], id: \.self) { mode in
                                    let selected = store.detailBackgroundModeRaw == mode
                                    Button {
                                        store.detailBackgroundModeRaw = mode
                                    } label: {
                                        Text(mode)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(selected ? Color.blue.opacity(0.24) : Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .strokeBorder(selected ? Color.blue : Color.white.opacity(0.12), lineWidth: 1.2)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }

                            Text("Match the page background to the main color from the backdrop.")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        .padding(16)

                        divider

                        detailToggle(
                            title: "Icon action row",
                            subtitle: "Show the actions as icons under the play button instead of behind a menu.",
                            isOn: $store.iconActionRow
                        )

                        divider

                        detailToggle(
                            title: "Pin logo to top on scroll",
                            subtitle: "Collapses the movie or show logo into the navigation bar as you scroll down.",
                            isOn: $store.pinLogoOnDetailScroll
                        )

                        divider

                        detailToggle(
                            title: "Spotlight Focus (Ken Burns)",
                            subtitle: "Adds a slow, subtle drift animation to hero posters on Home and Detail pages.",
                            isOn: $store.spotlightKenBurnsEnabled
                        )

                        divider

                        detailToggle(
                            title: "Mood Ring Theme Sync",
                            subtitle: "Gently shifts the ambient aura by time of day (blue morning, teal afternoon, amber evening, violet night).",
                            isOn: $store.moodRingThemeSync
                        )

                        divider

                        detailToggle(
                            title: "Hero Trailer Playback",
                            subtitle: "Play trailer previews in the metadata hero when a trailer is available.",
                            isOn: $store.heroTrailerAutoplay
                        )

                        divider

                        detailToggle(
                            title: "Start with sound",
                            subtitle: "Play the trailer unmuted. You can still mute it with the speaker button.",
                            isOn: $store.heroTrailerStartWithSound
                        )

                        divider

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("Trailer Start Delay")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.white)
                                Spacer()
                                Text(store.heroTrailerDelaySeconds == 0 ? "Instant" : "\(store.heroTrailerDelaySeconds)s")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.blue)
                            }
                            Text("Wait this long after the hero appears before the trailer starts.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.62))

                            Slider(
                                value: Binding(
                                    get: { Double(store.heroTrailerDelaySeconds) },
                                    set: { store.heroTrailerDelaySeconds = Int($0) }
                                ),
                                in: 0...10,
                                step: 1
                            )
                            .tint(.blue)
                        }
                        .padding(16)

                        divider

                        detailToggle(
                            title: "Tab Layout",
                            subtitle: "Group sections into tabs like the TV layout. Assign up to 3 sections per tab.",
                            isOn: $store.detailTabLayout
                        )

                        divider

                        // Episode Ratings
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Episode Ratings")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Text("Choose which episode ratings are visible.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.62))

                            HStack(spacing: 8) {
                                ForEach(["Show", "Hide", "Hide Unwatched"], id: \.self) { mode in
                                    let selected = store.episodeRatingsModeRaw == mode
                                    Button {
                                        store.episodeRatingsModeRaw = mode
                                    } label: {
                                        Text(mode)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(selected ? Color.blue.opacity(0.24) : Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .strokeBorder(selected ? Color.blue : Color.white.opacity(0.12), lineWidth: 1.2)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(16)

                        divider

                        detailToggle(
                            title: "Rating Map",
                            subtitle: "Show a color-coded map of episode ratings at the bottom of show and anime pages.",
                            isOn: $store.showRatingMap
                        )

                        divider

                        detailToggle(
                            title: "Shuffle",
                            subtitle: "Shuffle episodes from any series. Turning this off pauses shuffle.",
                            isOn: $store.enableEpisodeShuffle
                        )

                        divider

                        // Episode Cards Visual Preview Picker
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Episode Cards")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("Choose how episodes are rendered on the metadata screen.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.62))

                            HStack(spacing: 12) {
                                episodeCardPreview(
                                    style: "Horizontal",
                                    subtitle: "Backdrop-style row cards",
                                    isHorizontal: true
                                )
                                episodeCardPreview(
                                    style: "List",
                                    subtitle: "Detail-first stacked cards",
                                    isHorizontal: false
                                )
                            }
                        }
                        .padding(16)

                        divider

                        detailToggle(
                            title: "Blur Unwatched Episodes",
                            subtitle: "Blur episode thumbnails until watched to avoid spoilers.",
                            isOn: $store.blurUnwatchedSpoilers
                        )

                        divider

                        detailToggle(
                            title: "Show Cast & Crew",
                            subtitle: "Display cast chips on movie and series pages.",
                            isOn: $store.showCastOnDetails
                        )

                        divider

                        detailToggle(
                            title: "Show Episode Descriptions",
                            subtitle: "Display episode plot summaries in season lists.",
                            isOn: $store.showEpisodeDescriptions
                        )
                    }
                    .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 20)

                    // Reset to Default
                    Button(role: .destructive) {
                        store.detailBackgroundModeRaw = "Dominant Color"
                        store.iconActionRow = true
                        store.heroTrailerAutoplay = false
                        store.heroTrailerStartWithSound = false
                        store.heroTrailerDelaySeconds = 0
                        store.detailTabLayout = false
                        store.episodeRatingsModeRaw = "Show"
                        store.showRatingMap = true
                        store.enableEpisodeShuffle = true
                        store.episodeCardStyleRaw = "Horizontal"
                        store.blurUnwatchedSpoilers = false
                    } label: {
                        Text("Reset to Default")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 16)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, store.activeSession != nil ? 140 : 100)
            }
            .xoTrackScrollCollapse()
        }
        .navigationTitle("Detail Page")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func episodeCardPreview(style: String, subtitle: String, isHorizontal: Bool) -> some View {
        let selected = store.episodeCardStyleRaw == style
        return Button {
            store.episodeCardStyleRaw = style
        } label: {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                        .frame(height: 86)

                    if isHorizontal {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.white.opacity(0.12))
                            .frame(width: 96, height: 58)
                            .overlay(
                                VStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.28)).frame(width: 34, height: 3)
                                    Spacer()
                                }
                                .padding(8),
                                alignment: .topLeading
                            )
                    } else {
                        HStack(spacing: 8) {
                            RoundedRectangle(cornerRadius: 6).fill(Color.white.opacity(0.18)).frame(width: 44, height: 48)
                            VStack(alignment: .leading, spacing: 5) {
                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.35)).frame(width: 42, height: 4)
                                RoundedRectangle(cornerRadius: 2).fill(Color.white.opacity(0.22)).frame(width: 32, height: 4)
                                RoundedRectangle(cornerRadius: 2).fill(Color.blue.opacity(0.75)).frame(width: 38, height: 4)
                            }
                        }
                        .padding(10)
                    }

                    if selected {
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundStyle(.blue)
                            }
                            Spacer()
                        }
                        .padding(8)
                    }
                }

                VStack(spacing: 3) {
                    Text(style)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? .blue : .white)
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(12)
            .background(selected ? Color.blue.opacity(0.14) : Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(selected ? Color.blue : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func detailToggle(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.62))
            }
        }
        .tint(.blue)
        .padding(16)
    }

    private var divider: some View {
        Divider()
            .overlay(Color.white.opacity(0.08))
            .padding(.horizontal, 16)
    }
}

// MARK: - Other Layout Sub-Screens

struct CollectionsSettingsSubView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section {
                ForEach(store.homeShelfOrder) { shelf in
                    HStack(spacing: 12) {
                        Image(systemName: shelf.icon)
                            .foregroundStyle(store.isHomeShelfVisible(shelf) ? store.theme.accent : .secondary)
                            .frame(width: 22)
                        Text(shelf.rawValue)
                            .foregroundStyle(store.isHomeShelfVisible(shelf) ? .primary : .secondary)
                        Spacer()
                        Button {
                            store.toggleHomeShelfVisibility(shelf)
                        } label: {
                            Image(systemName: store.isHomeShelfVisible(shelf) ? "eye.fill" : "eye.slash")
                                .foregroundStyle(store.isHomeShelfVisible(shelf) ? store.theme.accent : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .onMove { source, destination in
                    store.moveHomeShelves(from: source, to: destination)
                }

                Button("Reset Shelf Order") {
                    store.resetHomeShelfOrder()
                }
                .foregroundStyle(.red)
            } header: {
                Text("Home Shelves (Drag to Reorder)")
            } footer: {
                Text("Tap the eye icon to pin or hide a shelf, or drag rows to customize your Home layout.")
            }

            Section("Catalog Labels") {
                Toggle("Show Source Labels (e.g. Xperience)", isOn: $store.showCatalogSourceLabels)
            }

            Section("Home Collections") {
                Toggle("Streaming Service Hero Cards", isOn: $store.showStreamingHeroCards)
                Toggle("Show Collections on Home", isOn: $store.showCollectionsOnHome)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL))
        .navigationTitle("Collections")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                EditButton()
            }
        }
    }
}

struct ContinueWatchingSettingsSubView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Live Preview") {
                if !store.showContinueWatching {
                    HStack(spacing: 8) {
                        Image(systemName: "eye.slash")
                            .foregroundStyle(.secondary)
                        Text("Continue Watching is hidden on Home.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 10)
                } else {
                    let previewFraction = max(0.0, min(1.0, store.watchedThreshold - 0.08))
                    let isDimmed = store.dimWatchedOnHome && previewFraction >= store.watchedThreshold
                    HStack(spacing: 12) {
                        ZStack(alignment: .bottomLeading) {
                            RoundedRectangle(cornerRadius: CGFloat(store.posterCornerRadius), style: .continuous)
                                .fill(store.theme.gradient)
                                .frame(
                                    width: store.preferEpisodeThumbnailsOnCW ? 136 : 74,
                                    height: store.preferEpisodeThumbnailsOnCW ? 78 : 108
                                )
                                .overlay(
                                    Image(systemName: store.preferEpisodeThumbnailsOnCW ? "play.rectangle.fill" : "film.fill")
                                        .font(.title3)
                                        .foregroundStyle(.white.opacity(0.65))
                                )
                            if store.showProgressBarOnCW {
                                GeometryReader { geo in
                                    VStack {
                                        Spacer()
                                        ZStack(alignment: .leading) {
                                            Capsule()
                                                .fill(Color.white.opacity(0.28))
                                                .frame(height: 3.5)
                                            Capsule()
                                                .fill(store.theme.accent)
                                                .frame(width: max(8, (geo.size.width - 16) * CGFloat(previewFraction)), height: 3.5)
                                        }
                                        .padding(.horizontal, 8)
                                        .padding(.bottom, 7)
                                    }
                                }
                            }
                        }
                        .frame(
                            width: store.preferEpisodeThumbnailsOnCW ? 136 : 74,
                            height: store.preferEpisodeThumbnailsOnCW ? 78 : 108
                        )
                        .opacity(isDimmed ? 0.5 : 1.0)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Severance")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text(store.preferEpisodeThumbnailsOnCW ? "S2 E4 · Woe's Hollow" : "Poster View · S2 E4")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("Watched threshold: \(Int(store.watchedThreshold * 100))%")
                                .font(.caption2)
                                .foregroundStyle(store.theme.accent)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 4)
                }
            }

            Section("Continue Watching") {
                Toggle("Show Continue Watching", isOn: $store.showContinueWatching)
                Toggle("Show Progress Bar", isOn: $store.showProgressBarOnCW)
                Toggle("Prefer Episode Thumbnails", isOn: $store.preferEpisodeThumbnailsOnCW)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Watched Threshold")
                        Spacer()
                        Text("\(Int(store.watchedThreshold * 100))%")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $store.watchedThreshold, in: 0.80...0.99, step: 0.01)
                }
                Toggle("Dim Watched on Home", isOn: $store.dimWatchedOnHome)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL))
        .navigationTitle("Continue Watching")
    }
}

struct PosterCardStyleSubView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Live Poster Preview") {
                HStack {
                    Spacer()
                    RoundedRectangle(cornerRadius: CGFloat(store.posterCornerRadius), style: .continuous)
                        .fill(store.theme.gradient)
                        .frame(width: CGFloat(store.posterCardWidth), height: CGFloat(store.posterCardWidth) * 1.5)
                        .shadow(color: store.cardDepthStyleRaw == "Flat" ? .clear : .black.opacity(store.cardDepthStyleRaw == "Glass" ? 0.35 : 0.55), radius: store.cardDepthStyleRaw == "Flat" ? 0 : 12, y: 6)
                        .overlay(
                            RoundedRectangle(cornerRadius: CGFloat(store.posterCornerRadius), style: .continuous)
                                .strokeBorder(store.cardDepthStyleRaw == "Glass" ? Color.white.opacity(0.28) : Color.clear, lineWidth: 1)
                        )
                        .overlay(
                            VStack {
                                Spacer()
                                HStack {
                                    Text("2026 | Sci-Fi")
                                        .font(.caption2)
                                    Spacer()
                                    if store.showPosterRatings {
                                        Text("★ 8.7")
                                            .font(.caption2.bold())
                                    }
                                }
                                .foregroundStyle(.white)
                                .padding(8)
                                .background(Color.black.opacity(0.45))
                            }
                            .clipShape(RoundedRectangle(cornerRadius: CGFloat(store.posterCornerRadius), style: .continuous))
                        )
                    Spacer()
                }
                .listRowBackground(Color.clear)
            }

            Section("Card Dimensions & Depth") {
                Picker("Card Depth Style", selection: $store.cardDepthStyleRaw) {
                    Text("Flat").tag("Flat")
                    Text("Elevated").tag("Elevated")
                    Text("Glass").tag("Glass")
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Card Width")
                        Spacer()
                        Text("\(Int(store.posterCardWidth)) pt")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $store.posterCardWidth, in: 95...150, step: 5)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Corner Radius")
                        Spacer()
                        Text("\(Int(store.posterCornerRadius)) pt")
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $store.posterCornerRadius, in: 6...20, step: 2)
                }

                Toggle("Show Poster Ratings", isOn: $store.showPosterRatings)
            }

            Section("Custom Poster URL Pattern") {
                TextField("https://.../poster/{id}.jpg (optional)", text: $store.customPosterPattern)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Poster Card Style")
    }
}

struct StreamsSettingsSubView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            Section("Live Stream Preview") {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        if store.showAddonLogoOnStreams {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(store.theme.accent.opacity(0.22))
                                    .frame(width: 30, height: 30)
                                Image(systemName: "bolt.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(store.theme.accent)
                            }
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text("Example.2026.2160p.REMUX")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                if store.preferCachedStreams {
                                    Text("CACHED")
                                        .font(.system(size: 9, weight: .bold))
                                        .foregroundStyle(.black)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(store.theme.accent, in: Capsule())
                                }
                            }
                            if store.showFileSizeOnStreams {
                                Text("54.2 GB · 62.4 Mbps · MKV")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }

                    if store.showQualityBadges {
                        HStack(spacing: 6) {
                            ForEach(["4K", "DV", "HDR10", "ATMOS"], id: \.self) { badge in
                                Text(badge)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Color.white.opacity(0.10), in: Capsule())
                                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
                            }
                        }
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Stream Display & Badges") {
                Toggle("Prefer Cached Streams", isOn: $store.preferCachedStreams)
                Toggle("Hide Low Quality (< 720p)", isOn: $store.hideLowQualityStreams)
                Toggle("Show Quality Badges (4K / DV / Atmos)", isOn: $store.showQualityBadges)
                Toggle("Show File Size & Bitrate Info", isOn: $store.showFileSizeOnStreams)
                Toggle("Show Addon Logo", isOn: $store.showAddonLogoOnStreams)
                Toggle("Show Stream Search", isOn: $store.showStreamSearch)
                Toggle("Group Streams by Addon", isOn: $store.groupStreamsByAddon)
                Toggle("Auto-Fallback on Error", isOn: $store.autoFallbackStreams)
                Toggle("Reuse Last Selected Link", isOn: $store.streamReuseLastLink)
            }

            Section("Sorting & Filters") {
                Picker("Sort Streams By", selection: $store.streamSortModeRaw) {
                    Text("Quality").tag("Quality")
                    Text("File Size").tag("Size")
                    Text("Cached First").tag("Cached First")
                    Text("Addon Order").tag("Addon Order")
                }
                Picker("Minimum Quality", selection: $store.streamMinQualityRaw) {
                    Text("Any").tag("Any")
                    Text("720p").tag("720p")
                    Text("1080p").tag("1080p")
                    Text("4K").tag("4K")
                }
                Picker("Dolby Vision Filter", selection: $store.streamDolbyVisionFilterRaw) {
                    Text("Allow All").tag("Allow All")
                    Text("Prefer").tag("Prefer")
                    Text("Exclude").tag("Exclude")
                }
                Picker("HDR Filter", selection: $store.streamHdrFilterRaw) {
                    Text("Allow All").tag("Allow All")
                    Text("Prefer").tag("Prefer")
                    Text("Exclude").tag("Exclude")
                }
                Picker("Max Results", selection: $store.streamMaxResults) {
                    Text("Unlimited").tag(0)
                    Text("15").tag(15)
                    Text("30").tag(30)
                    Text("50").tag(50)
                }
            }

            Section("Auto-Play Stream Selection") {
                Picker("Auto-Play Mode", selection: $store.streamAutoPlayModeRaw) {
                    Text("Ask").tag("Ask")
                    Text("First Result").tag("First Result")
                    Text("Fastest").tag("Fastest")
                    Text("Regex Match").tag("Regex Match")
                }
                if store.streamAutoPlayModeRaw == "Regex Match" {
                    TextField("Regex pattern (e.g. 2160p|HEVC)", text: $store.streamAutoPlayRegex)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Streams")
    }
}


struct SmartHomeSettingsSubView: View {
    @EnvironmentObject private var store: NuvioXOStore

    private var hiddenCount: Int {
        store.hiddenHomeRows.count + store.hiddenHomeTitleKeys.count
    }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $store.smartHomeEnabled) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Smart Home")
                            .font(.body.weight(.semibold))
                        Text("Builds Home from what you watch, the time of year, and the time of day. Off brings back the classic catalog Home.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section {
                Toggle(isOn: $store.smartHomePersonalizeEnabled) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Personalize Home")
                            .font(.body.weight(.medium))
                        Text("Choose and order rows by your taste. Off shows the same well-reviewed, seasonal rows to everyone.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!store.smartHomeEnabled)

                Toggle(isOn: $store.smartHomeUseHistory) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Use Viewing History")
                            .font(.body.weight(.medium))
                        Text("Let what you have watched shape Home. Off still uses ratings, favorites, and your feedback.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!store.smartHomeEnabled)

                Toggle(isOn: $store.smartHomeUseRatingsFavorites) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Use Ratings and Favorites")
                            .font(.body.weight(.medium))
                        Text("Let titles you loved or disliked count for more (or steer Home away).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!store.smartHomeEnabled)

                Toggle(isOn: $store.smartHomeSeasonalEnabled) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Seasonal Recommendations")
                            .font(.body.weight(.medium))
                        Text("Rows for the time of year, such as winter picks in December or horror in October.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!store.smartHomeEnabled)

                Toggle(isOn: $store.smartHomeShowUpcoming) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Show Upcoming Content")
                            .font(.body.weight(.medium))
                        Text("Rows of titles that are not out yet. Off keeps Home to what you can watch now.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .disabled(!store.smartHomeEnabled)
            }

            Section {
                NavigationLink {
                    HiddenHomeItemsSubView()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "eye.slash.fill")
                            .font(.subheadline)
                            .foregroundStyle(store.theme.accent)
                            .frame(width: 28, height: 28)
                            .background(store.theme.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Hidden Rows and Titles")
                                .font(.body.weight(.medium))
                            Text(hiddenCount == 0 ? "Nothing hidden" : "\(hiddenCount) hidden")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Home Layout")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HiddenHomeItemsSubView: View {
    @EnvironmentObject private var store: NuvioXOStore

    var body: some View {
        Form {
            if store.hiddenHomeRows.isEmpty && store.hiddenHomeTitleKeys.isEmpty {
                Section {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle")
                            .foregroundStyle(.secondary)
                        Text("Nothing is currently hidden from Home.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                if !store.hiddenHomeRows.isEmpty {
                    Section("Hidden Rows") {
                        ForEach(store.hiddenHomeRows, id: \.self) { rowId in
                            HStack {
                                Text(rowId.replacingOccurrences(of: "curated-", with: "").capitalized)
                                Spacer()
                                Button("Unhide") {
                                    store.unhideHomeRow(rowId)
                                }
                                .font(.caption.weight(.semibold))
                            }
                        }
                    }
                }
                if !store.hiddenHomeTitleKeys.isEmpty {
                    Section("Hidden Titles") {
                        ForEach(store.hiddenHomeTitleKeys, id: \.self) { key in
                            HStack {
                                Text(key)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                Spacer()
                                Button("Unhide") {
                                    store.unhideTitleOnHome(key)
                                }
                                .font(.caption.weight(.semibold))
                            }
                        }
                    }
                }
                Section {
                    Button(role: .destructive) {
                        store.clearAllHiddenHomeItems()
                    } label: {
                        Text("Unhide All Rows & Titles")
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL, amoled: store.amoledEnabled))
        .navigationTitle("Hidden Items")
        .navigationBarTitleDisplayMode(.inline)
    }
}
