import SwiftUI
import UIKit

struct ShuffleView: View {
    @EnvironmentObject private var store: NuvioXOStore
    let namespace: Namespace.ID

    @State private var category: ShuffleCategory = .any
    @State private var picked: MetaPreview?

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

            VStack(spacing: 18) {
                Picker("Category", selection: $category) {
                    ForEach(ShuffleCategory.allCases) { cat in
                        Text(cat.rawValue).tag(cat)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)

                Spacer(minLength: 8)

                if let picked {
                    VStack(spacing: 14) {
                        NavigationLink {
                            DetailsView(preview: picked)
                                .xoZoomTransition(id: "shuffle-\(picked.stableKey)", namespace: namespace)
                        } label: {
                            PosterCardView(item: picked, width: 190)
                                .xoMatchedSource(id: "shuffle-\(picked.stableKey)", namespace: namespace)
                        }
                        .buttonStyle(.plain)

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
                    }
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
                } else {
                    VStack(spacing: 12) {
                        Image(systemName: "dice.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(store.theme.accent)
                        Text("Can't Decide What to Watch?")
                            .font(.title3.bold())
                        Text("Roll a random movie, series, or anime from your active catalogs.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                }

                Spacer(minLength: 8)

                HStack(spacing: 12) {
                    Button {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.78)) {
                            picked = store.pickRandomTitle(category: category)
                        }
                    } label: {
                        Label(picked == nil ? "Roll Something" : "Roll Again", systemImage: "dice.fill")
                            .font(.headline)
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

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
                .padding(.bottom, store.activeSession != nil ? 168 : 108)
            }
        }
        .navigationTitle("Shuffle")
    }
}
