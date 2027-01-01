import SwiftUI
import UIKit

struct ShuffleView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let namespace: Namespace.ID

    @State private var category: ShuffleCategory = .any
    @State private var selectedGenre: String = "All"
    @State private var secondGenre: String = "None"
    @State private var minRating: Double = 0
    @State private var unwatchedOnly: Bool = false
    @State private var picked: MetaPreview?
    @State private var seenKeys: Set<String> = []
    @State private var dragOffset: CGSize = .zero

    private let moods: [String] = [
        "All", "Action", "Comedy", "Sci-Fi", "Thriller",
        "Drama", "Horror", "Romance", "Mystery", "Animation", "Documentary"
    ]
    private let ratingOptions: [(label: String, value: Double)] = [
        ("Any", 0),
        ("7.0+", 7.0),
        ("7.5+", 7.5),
        ("8.0+", 8.0)
    ]

    private var filteredPool: [MetaPreview] {
        var uniqueByKey: [String: MetaPreview] = [:]
        for item in store.homeSections.flatMap(\.items) {
            if uniqueByKey[item.stableKey] == nil {
                uniqueByKey[item.stableKey] = item
            }
        }
        var pool = Array(uniqueByKey.values)

        switch category {
        case .any:
            break
        case .movie:
            pool = pool.filter { $0.type == "movie" }
        case .series:
            pool = pool.filter { $0.type == "series" && !$0.isAnime }
        case .anime:
            pool = pool.filter { $0.isAnime }
        }

        if selectedGenre != "All" {
            let needle = selectedGenre.lowercased()
            pool = pool.filter { item in
                (item.genres ?? []).contains { g in
                    let low = g.lowercased()
                    return low.contains(needle) || (needle == "sci-fi" && low.contains("science fiction"))
                }
            }
        }
        if secondGenre != "None" && secondGenre != selectedGenre {
            let needle2 = secondGenre.lowercased()
            pool = pool.filter { item in
                (item.genres ?? []).contains { g in
                    let low = g.lowercased()
                    return low.contains(needle2) || (needle2 == "sci-fi" && low.contains("science fiction"))
                }
            }
        }

        if minRating > 0 {
            pool = pool.filter { item in
                guard let raw = item.imdbRating?.trimmingCharacters(in: .whitespacesAndNewlines),
                      let val = Double(raw) else { return false }
                let normalized = val > 10 ? val / 10.0 : val
                return normalized >= minRating
            }
        }

        if unwatchedOnly {
            pool = pool.filter { !store.isWatched($0) }
        }

        return pool
    }

    var body: some View {
        ZStack {
            AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL)

            if store.dynamicBackgroundEnabled {
                RadialGradient(
                    colors: [store.theme.accent.opacity(0.20), .clear],
                    center: .center,
                    startRadius: 20,
                    endRadius: 380
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Shuffle")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(filteredPool.count) matches")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.68))
                        .monospacedDigit()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.08), in: Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                Picker("Category", selection: $category) {
                    ForEach(ShuffleCategory.allCases) { cat in
                        Text(cat.rawValue).tag(cat)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .onChange(of: category) { _, _ in seenKeys.removeAll() }

                // Mood / Genre chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(moods, id: \.self) { mood in
                            let selected = selectedGenre == mood
                            Button {
                                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                selectedGenre = mood
                                seenKeys.removeAll()
                            } label: {
                                Text(mood)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selected ? .black : .white.opacity(0.88))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        selected ? store.theme.accent : Color.white.opacity(0.10),
                                        in: Capsule()
                                    )
                                    .overlay(
                                        Capsule().strokeBorder(selected ? Color.clear : Color.white.opacity(0.16), lineWidth: 0.6)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }

                // Single-line scrollable filter strip (prevents awkward pill wrapping)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Menu {
                            ForEach(ratingOptions, id: \.value) { opt in
                                Button {
                                    minRating = opt.value
                                    seenKeys.removeAll()
                                } label: {
                                    if minRating == opt.value {
                                        Label("Rating: \(opt.label)", systemImage: "checkmark")
                                    } else {
                                        Text("Rating: \(opt.label)")
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "star.fill")
                                    .font(.caption2)
                                    .foregroundStyle(.yellow)
                                Text(minRating > 0 ? String(format: "%.1f+", minRating) : "Any Rating")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .opacity(0.7)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.white.opacity(0.10), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6))
                            .fixedSize(horizontal: true, vertical: false)
                        }

                        Button {
                            UIImpactFeedbackGenerator(style: .light).impactOccurred()
                            unwatchedOnly.toggle()
                            seenKeys.removeAll()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: unwatchedOnly ? "eye.slash.fill" : "eye")
                                    .font(.caption2)
                                Text("Unwatched")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(unwatchedOnly ? .black : .white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(unwatchedOnly ? Color.white : Color.white.opacity(0.10), in: Capsule())
                            .overlay(Capsule().strokeBorder(unwatchedOnly ? Color.clear : Color.white.opacity(0.16), lineWidth: 0.6))
                            .fixedSize(horizontal: true, vertical: false)
                        }
                        .buttonStyle(.plain)

                        Menu {
                            Button("No 2nd Vibe") {
                                secondGenre = "None"
                                seenKeys.removeAll()
                            }
                            ForEach(moods.filter { $0 != "All" && $0 != selectedGenre }, id: \.self) { mood in
                                Button {
                                    secondGenre = mood
                                    seenKeys.removeAll()
                                } label: {
                                    if secondGenre == mood {
                                        Label("+ \(mood)", systemImage: "checkmark")
                                    } else {
                                        Text("+ \(mood)")
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "plus.circle.fill")
                                    .font(.caption2)
                                    .foregroundStyle(store.theme.accent)
                                Text(secondGenre == "None" ? "Blend" : "+ \(secondGenre)")
                                    .font(.caption.weight(.semibold))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(secondGenre == "None" ? Color.white.opacity(0.10) : store.theme.accent.opacity(0.28), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.6))
                            .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                    .padding(.horizontal, 16)
                }

                Spacer(minLength: 4)

                if let picked {
                    VStack(spacing: 12) {
                        NavigationLink {
                            DetailsView(preview: picked)
                                .xoZoomTransition(id: "shuffle-\(picked.stableKey)", namespace: namespace)
                        } label: {
                            PosterCardView(
                                item: picked,
                                width: 172,
                                isWatched: store.isWatched(picked),
                                dimIfWatched: false
                            )
                            .xoMatchedSource(id: "shuffle-\(picked.stableKey)", namespace: namespace)
                        }
                        .buttonStyle(.plain)
                        .offset(x: dragOffset.width, y: dragOffset.height * 0.2)
                        .rotationEffect(.degrees(Double(dragOffset.width / 22)))
                        .opacity(max(0.45, 1.0 - Double(abs(dragOffset.width) / 260)))
                        .gesture(
                            DragGesture(minimumDistance: 16)
                                .onChanged { value in
                                    dragOffset = value.translation
                                }
                                .onEnded { value in
                                    if abs(value.translation.width) > 95 {
                                        rollNext()
                                    }
                                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                        dragOffset = .zero
                                    }
                                }
                        )

                        Text(picked.name)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 24)

                        if let desc = picked.description, !desc.isEmpty {
                            Text(desc)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 28)
                        }

                        Text("Swipe card to skip")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: filteredPool.isEmpty ? "line.3.horizontal.decrease.circle" : "dice.fill")
                            .font(.system(size: 48))
                            .foregroundStyle(store.theme.accent)
                        Text(filteredPool.isEmpty ? "No Matches for These Filters" : "Can't Decide What to Watch?")
                            .font(.title3.bold())
                            .multilineTextAlignment(.center)
                        Text(
                            filteredPool.isEmpty
                                ? "Try lowering the minimum rating or picking another mood."
                                : "Pick a mood, then roll or swipe through matching titles."
                        )
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 12) {
                    Button {
                        rollNext()
                    } label: {
                        Label(picked == nil ? "Pick For Me" : "Roll Again", systemImage: "dice.fill")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(filteredPool.isEmpty ? Color.white.opacity(0.35) : .white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .disabled(filteredPool.isEmpty)

                    if let picked {
                        NavigationLink {
                            DetailsView(preview: picked)
                                .xoZoomTransition(id: "shuffle-btn-\(picked.stableKey)", namespace: namespace)
                        } label: {
                            Label("Details", systemImage: "play.fill")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 15)
                                .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 16)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, store.activeSession != nil ? 162 : 98)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private func rollNext() {
        let pool = filteredPool
        guard !pool.isEmpty else {
            picked = nil
            return
        }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        var candidates = pool.filter { !seenKeys.contains($0.stableKey) }
        if candidates.isEmpty {
            seenKeys.removeAll()
            candidates = pool.filter { $0.stableKey != picked?.stableKey }
            if candidates.isEmpty {
                candidates = pool
            }
        }
        guard let next = candidates.randomElement() else { return }
        seenKeys.insert(next.stableKey)
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
            picked = next
        }
    }
}
