import SwiftUI
import UIKit

// MARK: - Scroll Collapse Detection (Calibrated, Zero Gesture Interference)

struct ScrollCollapseTracker: ViewModifier {
    @EnvironmentObject private var store: NuvioXOStore
    @State private var anchorY: CGFloat = 0
    @State private var prevY: CGFloat = 0
    @State private var lastToggleTime: Date = .distantPast

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .onScrollGeometryChange(for: CGFloat.self) { geo in
                    geo.contentOffset.y + geo.contentInsets.top
                } action: { _, newY in
                    guard store.collapsibleTabBarEnabled, store.tabBarModeRaw != "Docked" else {
                        if store.isTabBarCollapsed { store.isTabBarCollapsed = false }
                        return
                    }

                    let step = newY - prevY
                    if (step > 0.5 && newY < anchorY) || (step < -0.5 && newY > anchorY) {
                        anchorY = prevY
                    }
                    prevY = newY

                    let now = Date()
                    guard now.timeIntervalSince(lastToggleTime) > 0.22 else { return }

                    let delta = newY - anchorY
                    if newY <= 12 {
                        if store.isTabBarCollapsed {
                            lastToggleTime = now
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                                store.isTabBarCollapsed = false
                            }
                        }
                        anchorY = newY
                    } else if newY > 24 && delta > 22 && !store.isTabBarCollapsed {
                        lastToggleTime = now
                        anchorY = newY
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                            store.isTabBarCollapsed = true
                        }
                    } else if delta < -22 && store.isTabBarCollapsed {
                        lastToggleTime = now
                        anchorY = newY
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
                            store.isTabBarCollapsed = false
                        }
                    }
                }
        } else {
            content
        }
    }
}

private struct HideTabBarModifier: ViewModifier {
    @EnvironmentObject private var store: NuvioXOStore
    @State private var didIncrement: Bool = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                if !didIncrement {
                    didIncrement = true
                    store.activeDetailCount += 1
                }
            }
            .onDisappear {
                if didIncrement {
                    didIncrement = false
                    store.activeDetailCount = max(0, store.activeDetailCount - 1)
                }
            }
    }
}

extension View {
    func xoTrackScrollCollapse() -> some View {
        modifier(ScrollCollapseTracker())
    }

    func xoHideTabBar() -> some View {
        modifier(HideTabBarModifier())
    }
}

// MARK: - Root Tab View

struct RootTabView: View {
    @EnvironmentObject private var store: NuvioXOStore
    @State private var selectedTab: AppTab = .home
    @State private var visitedTabs: Set<AppTab> = [.home]
    @Namespace private var heroNamespace

    var body: some View {
        ZStack(alignment: .bottom) {
            ZStack {
                ForEach(AppTab.allCases) { tab in
                    if visitedTabs.contains(tab) || selectedTab == tab {
                        tabContent(for: tab)
                            .opacity(selectedTab == tab ? 1 : 0)
                            .allowsHitTesting(selectedTab == tab)
                            .zIndex(selectedTab == tab ? 1 : 0)
                            .accessibilityHidden(selectedTab != tab)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.easeOut(duration: 0.18), value: selectedTab)
            .onChange(of: selectedTab) { _, newTab in
                if !visitedTabs.contains(newTab) {
                    visitedTabs.insert(newTab)
                }
                if newTab == .home {
                    NotificationCenter.default.post(name: Notification.Name("xo.homeTabBecameActive"), object: nil)
                } else {
                    NotificationCenter.default.post(name: Notification.Name("xo.pauseAllTrailers"), object: nil)
                }
                if store.isTabBarCollapsed {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        store.isTabBarCollapsed = false
                    }
                }
            }

            VStack(spacing: 10) {
                if let session = store.activeSession, !store.isPlayerPresented {
                    DockedMiniPlayerBar(session: session)
                        .padding(.horizontal, 16)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if store.activeDetailCount == 0 {
                    FloatingLiquidNavBar(
                        selectedTab: $selectedTab,
                        isCollapsed: (store.tabBarModeRaw != "Docked") && store.collapsibleTabBarEnabled && store.isTabBarCollapsed,
                        isDocked: store.tabBarModeRaw == "Docked"
                    )
                    .padding(.horizontal, store.tabBarModeRaw == "Docked" ? 0 : 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .padding(.bottom, store.tabBarModeRaw == "Docked" ? 0 : 8)
            .ignoresSafeArea(.container, edges: .bottom)
            .animation(.spring(response: 0.36, dampingFraction: 0.86), value: store.activeDetailCount)
        }
        .fullScreenCover(isPresented: $store.isPlayerPresented) {
            if let session = store.activeSession {
                PlayerView(session: session)
                    .id(session.id)
                    .environmentObject(store)
            }
        }
        .sheet(item: $store.quickTrailerItem) { item in
            QuickTrailerPreviewSheet(item: item)
                .environmentObject(store)
        }
        .onReceive(NotificationCenter.default.publisher(for: playerPictureInPictureRestoreUINotification)) { _ in
            if store.activeSession != nil, !store.isPlayerPresented {
                store.isPlayerPresented = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: playerPictureInPictureDidStopNotification)) { _ in
            if !store.isPlayerPresented {
                store.isMiniPlayerPlaying = false
            }
        }
    }

    @ViewBuilder
    private func tabContent(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            NavigationStack { HomeView(namespace: heroNamespace) }
        case .search:
            NavigationStack { SearchView(namespace: heroNamespace) }
        case .library:
            NavigationStack { LibraryView(namespace: heroNamespace) }
        case .shuffle:
            NavigationStack { ShuffleView(namespace: heroNamespace) }
        case .settings:
            NavigationStack { SettingsView().environmentObject(store) }
        }
    }
}

// MARK: - Collapsible Floating Liquid Glass Tab Bar with Fluid Scrubbing Lens

private struct FloatingLiquidNavBar: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Binding var selectedTab: AppTab
    let isCollapsed: Bool
    let isDocked: Bool

    @State private var isDraggingExpanded: Bool = false
    @State private var hoveredIdx: Int? = nil
    @State private var dragLocationX: CGFloat? = nil
    @State private var dragVelocityX: CGFloat = 0
    @State private var isDraggingMini: Bool = false
    @State private var miniHoveredTab: AppTab?
    @State private var miniDragX: CGFloat = 0
    @State private var expandedWidth: CGFloat = 320

    private let tabs = AppTab.allCases

    var body: some View {
        if isCollapsed {
            ZStack(alignment: .bottomLeading) {
                if isDraggingMini {
                    miniScrubberMagnifier
                        .offset(y: -60)
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }

                HStack(spacing: 10) {
                    if store.tabBarStyle == .cornerOrb {
                        cornerOrbButton
                        Spacer()
                    } else {
                        miniPillButton

                        Spacer()

                        Button {
                            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.80)) {
                                selectedTab = .search
                                store.isTabBarCollapsed = false
                            }
                        } label: {
                            liquidGlassCircleChrome
                                .overlay {
                                    Image(systemName: "magnifyingglass")
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white)
                                }
                                .frame(width: 46, height: 46)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .shadow(color: .black.opacity(0.34), radius: 10, y: 4)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
        } else {
            expandedBar
                .transition(.scale(scale: 0.96).combined(with: .opacity))
        }
    }

    private var miniPillButton: some View {
        HStack(spacing: 8) {
            Image(systemName: (miniHoveredTab ?? selectedTab).systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(store.theme.accent)
            Text((miniHoveredTab ?? selectedTab).rawValue)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            Image(systemName: isDraggingMini ? "arrow.left.and.right" : "chevron.up")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white.opacity(0.6))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background { liquidGlassPillChrome }
        .scaleEffect(isDraggingMini ? 1.04 : 1.0)
        .onTapGesture {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                store.isTabBarCollapsed = false
            }
        }
        .highPriorityGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .local)
                .onChanged { value in
                    if !isDraggingMini {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            isDraggingMini = true
                        }
                    }
                    let scrubberWidth: CGFloat = 270
                    let clampedX = min(max(value.location.x, 0), scrubberWidth)
                    miniDragX = clampedX
                    let idx = min(max(Int((clampedX / scrubberWidth) * CGFloat(tabs.count)), 0), tabs.count - 1)
                    let target = tabs[idx]
                    if miniHoveredTab != target {
                        miniHoveredTab = target
                        UISelectionFeedbackGenerator().selectionChanged()
                    }
                }
                .onEnded { _ in
                    if let target = miniHoveredTab {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            selectedTab = target
                        }
                    }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        isDraggingMini = false
                        miniHoveredTab = nil
                    }
                }
        )
    }

    private var cornerOrbButton: some View {
        let activeTab = miniHoveredTab ?? selectedTab
        return ZStack {
            liquidGlassCircleChrome
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.55),
                                    store.theme.accent.opacity(0.68),
                                    Color.white.opacity(0.18)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.05
                        )
                )
            Image(systemName: activeTab.systemImage)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(store.theme.accent)
        }
        .frame(width: 52, height: 52)
        .scaleEffect(isDraggingMini ? 1.08 : 1.0)
        .contentShape(Circle())
        .onTapGesture {
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                store.isTabBarCollapsed = false
            }
        }
        .highPriorityGesture(
            DragGesture(minimumDistance: 6, coordinateSpace: .local)
                .onChanged { value in
                    if !isDraggingMini {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            isDraggingMini = true
                        }
                    }
                    let scrubberWidth: CGFloat = 270
                    let clampedX = min(max(value.location.x, 0), scrubberWidth)
                    miniDragX = clampedX
                    let idx = min(max(Int((clampedX / scrubberWidth) * CGFloat(tabs.count)), 0), tabs.count - 1)
                    let target = tabs[idx]
                    if miniHoveredTab != target {
                        miniHoveredTab = target
                        UISelectionFeedbackGenerator().selectionChanged()
                    }
                }
                .onEnded { _ in
                    if let target = miniHoveredTab {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                            selectedTab = target
                        }
                    }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        isDraggingMini = false
                        miniHoveredTab = nil
                    }
                }
        )
    }

    private var miniScrubberMagnifier: some View {
        let scrubberWidth: CGFloat = 270
        let itemWidth = scrubberWidth / CGFloat(tabs.count)
        let activeIdx = tabs.firstIndex(of: miniHoveredTab ?? selectedTab) ?? 0

        return ZStack(alignment: .leading) {
            Capsule(style: .continuous)
                .fill(.ultraThinMaterial)
                .frame(width: scrubberWidth, height: 54)
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [.white.opacity(0.45), .white.opacity(0.10), .white.opacity(0.32)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.0
                        )
                )
                .shadow(color: .black.opacity(0.45), radius: 16, y: 6)

            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.32), Color.white.opacity(0.08), store.theme.accent.opacity(0.22)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.92), Color.white.opacity(0.18), Color.white.opacity(0.45)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.25
                        )
                )
                .frame(width: itemWidth + 10, height: 48)
                .scaleEffect(1.14)
                .shadow(color: store.theme.accent.opacity(0.38), radius: 12, y: 3)
                .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.84), value: activeIdx)
                .offset(x: {
                    let lensW = itemWidth + 8
                    if isDraggingMini {
                        return min(max(miniDragX - lensW * 0.5, -2), scrubberWidth - lensW + 2)
                    }
                    return CGFloat(activeIdx) * itemWidth - 4
                }())

            HStack(spacing: 0) {
                ForEach(Array(tabs.enumerated()), id: \.element.id) { idx, tab in
                    let hovered = idx == activeIdx
                    VStack(spacing: 2) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: hovered ? 18 : 14, weight: hovered ? .bold : .medium))
                        Text(tab.rawValue)
                            .font(.system(size: 8.5, weight: hovered ? .bold : .medium))
                    }
                    .foregroundStyle(hovered ? .white : .white.opacity(0.65))
                    .frame(width: itemWidth, height: 54)
                    .scaleEffect(hovered ? 1.10 : 1.0)
                    .animation(.spring(response: 0.22, dampingFraction: 0.78), value: hovered)
                }
            }
        }
        .frame(width: scrubberWidth, height: 54)
    }

    private func indexForX(_ x: CGFloat) -> Int {
        let usable = max(expandedWidth - 16, 200)
        let relX = min(max(x - 8, 0), usable - 0.01)
        return min(max(Int((relX / usable) * CGFloat(tabs.count)), 0), tabs.count - 1)
    }

    @ViewBuilder
    private var liquidGlassBarTrackChrome: some View {
        let shape = RoundedRectangle(cornerRadius: isDocked ? 0 : 30, style: .continuous)
#if compiler(>=6.2)
        if #available(iOS 26.0, *), store.glassUIEnabled && !isDocked {
            shape
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            refinedLiquidGlassSurface(shape: shape, isCircle: false)
        }
#else
        refinedLiquidGlassSurface(shape: shape, isCircle: false)
#endif
    }

    private func refinedLiquidGlassSurface<S: InsettableShape>(shape: S, isCircle: Bool) -> some View {
        ZStack {
            shape.fill(.ultraThinMaterial)
            shape.fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isCircle ? 0.24 : 0.20),
                        Color.black.opacity(0.18),
                        Color.black.opacity(0.30)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            shape.strokeBorder(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.58),
                        Color.white.opacity(0.14),
                        store.theme.accent.opacity(0.26),
                        Color.white.opacity(0.28)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.95
            )
        }
    }

    @ViewBuilder
    private var liquidGlassPillChrome: some View {
        let shape = Capsule(style: .continuous)
#if compiler(>=6.2)
        if #available(iOS 26.0, *), store.glassUIEnabled {
            shape
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            shape
                .fill(.ultraThinMaterial)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.55), .white.opacity(0.10), .white.opacity(0.28)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                )
        }
#else
        refinedLiquidGlassSurface(shape: shape, isCircle: false)
#endif
    }

    @ViewBuilder
    private var liquidGlassCircleChrome: some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *), store.glassUIEnabled {
            Circle()
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: Circle())
        } else {
            ZStack {
                Circle().fill(.ultraThinMaterial)
                Circle().fill(
                    LinearGradient(
                        colors: [Color.white.opacity(0.28), Color.white.opacity(0.04), store.theme.accent.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                Circle().strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.75), Color.white.opacity(0.12), Color.white.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.0
                )
            }
        }
#else
        refinedLiquidGlassSurface(shape: Circle(), isCircle: true)
#endif
    }

    @ViewBuilder
    private var liquidGlassLensBody: some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            Capsule(style: .continuous)
                .fill(Color.clear)
                .glassEffect(.regular.interactive(), in: Capsule(style: .continuous))
        } else {
            opticalLiquidGlassLens
        }
#else
        opticalLiquidGlassLens
#endif
    }

    private var opticalLiquidGlassLens: some View {
        Capsule(style: .continuous)
            .fill(
                RadialGradient(
                    colors: [
                        Color.white.opacity(isDraggingExpanded ? 0.14 : 0.14),
                        store.theme.accent.opacity(isDraggingExpanded ? 0.06 : 0.14)
                    ],
                    center: .center,
                    startRadius: 2,
                    endRadius: 46
                )
            )
            // Liquid top-to-bottom specular meniscus (reuses bar track backdrop blur for 120Hz smoothness)
            .overlay(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDraggingExpanded ? 0.50 : 0.16),
                                Color.white.opacity(0.03),
                                Color.clear,
                                Color.white.opacity(isDraggingExpanded ? 0.22 : 0.06)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            // Prismatic chromatic edge refraction (iOS 26 Liquid Glass lens rim)
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        AngularGradient(
                            colors: isDraggingExpanded
                                ? [
                                    Color.white.opacity(0.95),
                                    Color(red: 0.54, green: 0.92, blue: 1.0).opacity(0.86),
                                    Color.white.opacity(0.32),
                                    Color(red: 0.98, green: 0.62, blue: 0.92).opacity(0.72),
                                    Color(red: 0.62, green: 0.86, blue: 1.0).opacity(0.80),
                                    Color.white.opacity(0.95)
                                ]
                                : [
                                    Color.white.opacity(0.62),
                                    store.theme.accent.opacity(0.48),
                                    Color.white.opacity(0.18),
                                    Color.white.opacity(0.48)
                                ],
                            center: .center
                        ),
                        lineWidth: isDraggingExpanded ? 1.8 : 1.0
                    )
            )
            // Soft inner caustic lip for curved glass depth
            .overlay(
                Capsule(style: .continuous)
                    .inset(by: 1.4)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDraggingExpanded ? 0.66 : 0.14),
                                Color.clear,
                                Color.white.opacity(isDraggingExpanded ? 0.30 : 0.04)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.9
                    )
            )
            .clipShape(Capsule(style: .continuous))
    }

    private var expandedBar: some View {
        let selectedIdx = tabs.firstIndex(of: selectedTab) ?? 0
        let activeIdx = isDraggingExpanded ? (hoveredIdx ?? selectedIdx) : selectedIdx
        let usableWidth = max(expandedWidth - 16, 200)
        let slotWidth = usableWidth / CGFloat(tabs.count)
        let pillWidth = isDraggingExpanded ? (slotWidth + 24) : max(slotWidth - 2, 40)
        let pillHeight: CGFloat = isDraggingExpanded ? 74 : 48

        let speedFactor = isDraggingExpanded ? min(abs(dragVelocityX) / 1200.0, 1.0) : 0.0
        let lensScaleX: CGFloat = isDraggingExpanded ? (1.06 + speedFactor * 0.14) : 1.0
        let lensScaleY: CGFloat = isDraggingExpanded ? (1.06 - speedFactor * 0.07) : 1.0

        let pillOffsetX: CGFloat = {
            if isDraggingExpanded, let dx = dragLocationX {
                let minX: CGFloat = -8
                let maxX = max(minX, expandedWidth - pillWidth + 8)
                return min(max(dx - pillWidth * 0.5, minX), maxX)
            }
            return 8 + CGFloat(selectedIdx) * slotWidth + (slotWidth - pillWidth) * 0.5
        }()

        return ZStack(alignment: .leading) {
            // Track capsule sits behind so the optical lens can visibly overflow above & below
            liquidGlassBarTrackChrome
                .shadow(color: .black.opacity(0.38), radius: 18, y: 7)

            // Tab Slots with continuous optical loupe magnification
            HStack(spacing: 0) {
                ForEach(Array(tabs.enumerated()), id: \.element.id) { idx, tab in
                    let isSelected = idx == activeIdx
                    let slotCenterX = 8 + (CGFloat(idx) + 0.5) * slotWidth
                    let proximity: CGFloat = {
                        guard isDraggingExpanded, let dx = dragLocationX else { return isSelected ? 0.25 : 0 }
                        return max(0, 1.0 - abs(slotCenterX - dx) / max(slotWidth * 1.15, 1))
                    }()
                    let itemScale: CGFloat = isDraggingExpanded ? (1.0 + proximity * 0.26) : (isSelected ? 1.03 : 1.0)

                    VStack(spacing: 2.5) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 16, weight: isSelected ? .bold : .medium))
                        Text(tab.rawValue)
                            .font(.system(size: 9.5, weight: isSelected ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? store.theme.accent : .white.opacity(isDraggingExpanded ? (0.58 + Double(proximity) * 0.42) : 0.72))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .scaleEffect(itemScale)
                    .contentShape(Rectangle())
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)

            // True overflowing Liquid Glass optical magnifier lens
            liquidGlassLensBody
                .frame(width: pillWidth, height: pillHeight)
                .scaleEffect(x: lensScaleX, y: lensScaleY, anchor: .center)
                .shadow(color: isDraggingExpanded ? .black.opacity(0.38) : .clear, radius: 12, y: 5)
                .offset(x: pillOffsetX)
                .animation(isDraggingExpanded ? nil : .spring(response: 0.38, dampingFraction: 0.64), value: selectedIdx)
                .animation(.spring(response: 0.32, dampingFraction: 0.66), value: isDraggingExpanded)
                .allowsHitTesting(false)
        }
        .frame(height: 58)
        .contentShape(Rectangle())
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { expandedWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, w in expandedWidth = w }
            }
        )
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    let horizontalMovement = abs(value.translation.width)
                    let verticalMovement = abs(value.translation.height)
                    let idx = indexForX(value.location.x)

                    if isDraggingExpanded || (horizontalMovement >= 2 && horizontalMovement >= verticalMovement * 0.45) {
                        if !isDraggingExpanded {
                            withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.76)) {
                                isDraggingExpanded = true
                            }
                        }
                        var tx = Transaction()
                        tx.animation = nil
                        withTransaction(tx) {
                            dragLocationX = value.location.x
                            let clampedVel = min(max(value.velocity.width, -1600), 1600)
                            dragVelocityX = dragVelocityX * 0.55 + clampedVel * 0.45
                        }
                        if hoveredIdx != idx {
                            withAnimation(.interactiveSpring(response: 0.18, dampingFraction: 0.78)) {
                                hoveredIdx = idx
                            }
                            UISelectionFeedbackGenerator().selectionChanged()
                        }
                    }
                }
                .onEnded { value in
                    let idx = hoveredIdx ?? indexForX(value.location.x)
                    let targetTab = tabs[idx]

                    if isDraggingExpanded {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.72)) {
                            selectedTab = targetTab
                            isDraggingExpanded = false
                            dragLocationX = nil
                            dragVelocityX = 0
                            hoveredIdx = nil
                        }
                    } else if store.collapsibleTabBarEnabled && value.translation.height > 14 {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
                            store.isTabBarCollapsed = true
                        }
                    } else {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.74)) {
                            selectedTab = targetTab
                        }
                    }
                }
        )
    }
}

private struct DockedMiniPlayerBar: View {
    @EnvironmentObject private var store: NuvioXOStore
    let session: PlaybackSession

    var body: some View {
        HStack(spacing: 12) {
            Button {
                store.isPlayerPresented = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "play.tv.fill")
                        .font(.title3)
                        .foregroundStyle(store.theme.accent)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(session.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        if let sub = session.subtitle {
                            Text(sub)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer()

            Button {
                store.isPlayerPresented = true
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(8)
            }

            Button {
                withAnimation(.snappy) {
                    store.activeSession = nil
                    store.isMiniPlayerPlaying = false
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(8)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 20)
        .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
    }
}

private struct QuickTrailerPreviewSheet: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss
    let item: MetaPreview

    @State private var trailerKey: String? = nil
    @State private var isLoading: Bool = true

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if isLoading {
                    ProgressView("Loading trailer…")
                        .tint(.white)
                        .foregroundStyle(.white)
                } else if let key = trailerKey, !key.isEmpty {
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
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
        .preferredColorScheme(.dark)
        .task(id: item.stableKey) {
            isLoading = true
            let details = await store.fetchDetails(for: item)
            trailerKey = details?.primaryYouTubeTrailerId
            isLoading = false
        }
    }
}
