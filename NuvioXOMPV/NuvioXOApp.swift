import SwiftUI
import UIKit

@main
struct NuvioXOApp: App {
    @StateObject private var store = NuvioXOStore()
    @State private var showLaunchSplash: Bool = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                RootTabView()
                    .environmentObject(store)

                if showLaunchSplash {
                    IconMatchedLaunchSplashView(accent: store.theme.accent) {
                        showLaunchSplash = false
                    }
                    .zIndex(999)
                }
            }
            .preferredColorScheme(.dark)
            .tint(store.theme.accent)
        }
    }
}

private struct IconMatchedLaunchSplashView: View {
    let accent: Color
    let onFinish: () -> Void

    @State private var iconScale: CGFloat = 0.80
    @State private var iconOpacity: Double = 0.0
    @State private var glowScale: CGFloat = 0.65
    @State private var overlayOpacity: Double = 1.0

    private var activeIconImage: UIImage? {
        let iconName = UIApplication.shared.alternateIconName ?? "AppIcon"
        if let img = UIImage(named: iconName) {
            return img
        }
        return UIImage(named: "AppIcon")
    }

    var body: some View {
        ZStack {
            Color(red: 0.024, green: 0.027, blue: 0.043)
                .ignoresSafeArea()

            Circle()
                .fill(accent.opacity(0.28))
                .frame(width: 240, height: 240)
                .blur(radius: 56)
                .scaleEffect(glowScale)

            VStack(spacing: 16) {
                Group {
                    if let uiImage = activeIconImage {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(accent.gradient)
                            Image(systemName: "play.fill")
                                .font(.system(size: 40, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                .frame(width: 104, height: 104)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: accent.opacity(0.35), radius: 28, y: 10)
                .scaleEffect(iconScale)
                .opacity(iconOpacity)

                Text("Nuvio XO")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white.opacity(0.92))
                    .opacity(iconOpacity)
            }
        }
        .opacity(overlayOpacity)
        .allowsHitTesting(false)
        .task {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.72)) {
                iconScale = 1.0
                iconOpacity = 1.0
                glowScale = 1.15
            }
            try? await Task.sleep(nanoseconds: 620_000_000)
            withAnimation(.easeInOut(duration: 0.28)) {
                iconScale = 1.12
                glowScale = 1.45
                overlayOpacity = 0.0
            }
            try? await Task.sleep(nanoseconds: 300_000_000)
            onFinish()
        }
    }
}
