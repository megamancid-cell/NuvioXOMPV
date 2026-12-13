import SwiftUI

struct NuvioAccountSheet: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    @State private var email: String = ""
    @State private var password: String = ""
    @State private var isSignUp: Bool = false
    @State private var showServerConfig: Bool = false
    @State private var isBusy: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AuraBackgroundView(
                    theme: store.theme,
                    enabled: store.dynamicBackgroundEnabled,
                    customImageURL: store.customBackgroundImageURL
                )

                Form {
                    if let session = store.accountSession {
                        Section("Signed In") {
                            HStack {
                                Label(session.email, systemImage: "person.crop.circle.fill.badge.checkmark")
                                    .foregroundStyle(.white)
                                Spacer()
                            }

                            Stepper("Profile ID: \(store.accountProfileId)", value: $store.accountProfileId, in: 1...10)

                            Button {
                                syncNow()
                            } label: {
                                HStack {
                                    Label("Sync Addons, Plugins & Library", systemImage: "arrow.triangle.2.circlepath")
                                    Spacer()
                                    if store.isSyncingAccount {
                                        ProgressView()
                                    }
                                }
                            }
                            .disabled(store.isSyncingAccount)

                            if let summary = store.lastSyncSummary {
                                Text(summary)
                                    .font(.caption)
                                    .foregroundStyle(store.theme.accent)
                            }
                        }

                        if !store.syncedPlugins.isEmpty {
                            Section("Synced Plugins (\(store.syncedPlugins.count))") {
                                ForEach(store.syncedPlugins) { plugin in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(plugin.name)
                                                .font(.subheadline.weight(.medium))
                                            if let version = plugin.version {
                                                Text("v\(version)")
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Spacer()
                                        Text((plugin.enabled ?? true) ? "Active" : "Disabled")
                                            .font(.caption)
                                            .foregroundStyle((plugin.enabled ?? true) ? store.theme.accent : .secondary)
                                    }
                                }
                            }
                        }

                        Section {
                            Button(role: .destructive) {
                                store.signOutNuvioAccount()
                            } label: {
                                Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                            }
                        }
                    } else {
                        Section {
                            Picker("Mode", selection: $isSignUp) {
                                Text("Sign In").tag(false)
                                Text("Create Account").tag(true)
                            }
                            .pickerStyle(.segmented)

                            TextField("Email", text: $email)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.emailAddress)

                            SecureField("Password", text: $password)

                            Stepper("Profile ID: \(store.accountProfileId)", value: $store.accountProfileId, in: 1...10)
                        } header: {
                            Text("Nuvio Account")
                        } footer: {
                            Text("Sign in with your Nuvio account to carry over Stremio addons, plugins, library items, and watch progress.")
                        }

                        Section {
                            DisclosureGroup("Server Config (Supabase)", isExpanded: $showServerConfig) {
                                TextField("Supabase URL (https://xxx.supabase.co)", text: $store.supabaseURL)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .keyboardType(.URL)
                                    .font(.caption)

                                SecureField("Supabase Anon / Publishable Key", text: $store.supabaseAnonKey)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                                    .font(.caption)

                                Button("Reset to Official Nuvio Server") {
                                    store.supabaseURL = "https://api.nuvio.tv"
                                    store.supabaseAnonKey = "sb_publishable_1Clq8rlTVACkdcZuqr6_AD__xUUC_EN"
                                }
                                .font(.caption)
                                .foregroundStyle(store.theme.accent)
                            }
                        } footer: {
                            Text("Pre-configured for the official Nuvio backend (api.nuvio.tv). Edit only if using a self-hosted instance.")
                        }

                        if let errorMessage {
                            Section {
                                Text(errorMessage)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }

                        Section {
                            Button {
                                performSignIn()
                            } label: {
                                HStack {
                                    Spacer()
                                    if isBusy {
                                        ProgressView()
                                    } else {
                                        Text(isSignUp ? "Create Account & Sync" : "Sign In & Sync")
                                            .fontWeight(.semibold)
                                    }
                                    Spacer()
                                }
                            }
                            .disabled(isBusy || email.isEmpty || password.isEmpty)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
            }
            .navigationTitle("Nuvio Account")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                if store.supabaseURL.isEmpty || store.supabaseAnonKey.isEmpty {
                    showServerConfig = true
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func performSignIn() {
        errorMessage = nil
        isBusy = true
        Task {
            do {
                try await store.signInNuvioAccount(email: email, password: password, isSignUp: isSignUp)
            } catch {
                errorMessage = error.localizedDescription
            }
            isBusy = false
        }
    }

    private func syncNow() {
        errorMessage = nil
        Task {
            do {
                try await store.syncNuvioAccount()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
