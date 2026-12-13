import SwiftUI

struct PluginsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    @State private var manifestURLInput: String = ""
    @State private var isInstalling: Bool = false
    @State private var installError: String?
    @State private var installSuccess: String?

    @State private var providerSearch: String = ""
    @State private var showTestAllSheet: Bool = false
    @State private var testAllTitle: String = "The Batman"
    @State private var testAllTMDBId: String = "414906"
    @State private var testAllType: String = "movie"
    @State private var isTestingProviders: Bool = false
    @State private var testResults: [(provider: String, count: Int)] = []

    @State private var testingSingleId: String? = nil
    @State private var singleTestAlert: String? = nil
    @State private var configProvider: PluginProvider? = nil

    private var totalProviders: Int {
        store.pluginRepositories.reduce(0) { $0 + $1.providers.count }
    }

    private var allProviders: [PluginProvider] {
        let flat = store.pluginRepositories.flatMap(\.providers)
        let q = providerSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return flat }
        return flat.filter {
            $0.name.localizedCaseInsensitiveContains(q) ||
            $0.repoName.localizedCaseInsensitiveContains(q) ||
            $0.description.localizedCaseInsensitiveContains(q)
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

            List {
                overviewSection
                addRepositorySection
                installedRepositoriesSection
                providersSection
            }
            .scrollContentBackground(.hidden)
        }
        .navigationTitle("Plugins")
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $showTestAllSheet) {
            testProvidersSheet
        }
        .sheet(item: $configProvider) { provider in
            providerConfigSheet(provider)
        }
        .alert("Provider Test", isPresented: Binding(
            get: { singleTestAlert != nil },
            set: { if !$0 { singleTestAlert = nil } }
        )) {
            Button("OK", role: .cancel) { singleTestAlert = nil }
        } message: {
            Text(singleTestAlert ?? "")
        }
    }

    // MARK: - Overview

    private var overviewSection: some View {
        Section {
            HStack(spacing: 8) {
                overviewPill("\(store.pluginRepositories.count) repos")
                overviewPill("\(totalProviders) providers")
                overviewPill(store.enablePluginsGlobally ? "Plugins enabled" : "Plugins disabled", accent: store.enablePluginsGlobally)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))

            Toggle(isOn: $store.enablePluginsGlobally) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Enable plugin providers globally")
                        .font(.subheadline.weight(.semibold))
                    Text("Use JavaScript scraper repositories during stream discovery.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(store.theme.accent)
            .listRowBackground(store.theme.elevated)

            Toggle(isOn: $store.groupPluginsByRepository) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Group plugin providers by repository")
                        .font(.subheadline.weight(.semibold))
                    Text("In Streams, show one provider per repository instead of one per source.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .tint(store.theme.accent)
            .listRowBackground(store.theme.elevated)

            VStack(alignment: .leading, spacing: 8) {
                Text("Scrapers at once")
                    .font(.subheadline.weight(.semibold))
                Text("How many plugin scrapers run at the same time during a source search. Fewer uses less memory; unlimited finishes fastest on strong devices.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker("Scrapers at once", selection: $store.scrapersAtOnce) {
                    ForEach(ScrapersConcurrencyOption.allCases) { opt in
                        Text(opt.label).tag(opt.rawValue)
                    }
                }
                .pickerStyle(.segmented)
            }
            .padding(.vertical, 4)
            .listRowBackground(store.theme.elevated)
        } header: {
            Text("OVERVIEW")
        }
    }

    private func overviewPill(_ text: String, accent: Bool = false) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(accent ? store.theme.accent : .white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(store.theme.elevated, in: Capsule())
    }

    // MARK: - Add Repository

    private var addRepositorySection: some View {
        Section {
            TextField("Plugin manifest URL", text: $manifestURLInput)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .listRowBackground(store.theme.elevated)

            Button {
                installRepo()
            } label: {
                HStack {
                    if isInstalling {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Image(systemName: "arrow.down.circle.fill")
                    }
                    Text(isInstalling ? "Installing Repository…" : "Install Plugin Repository")
                        .font(.subheadline.weight(.semibold))
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(store.theme.accent)
            .disabled(isInstalling || manifestURLInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))

            if let installError {
                Text(installError)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .listRowBackground(store.theme.elevated)
            }
            if let installSuccess {
                Text(installSuccess)
                    .font(.caption)
                    .foregroundStyle(store.theme.accent)
                    .listRowBackground(store.theme.elevated)
            }
        } header: {
            Text("ADD REPOSITORY")
        }
    }

    // MARK: - Installed Repositories

    private var installedRepositoriesSection: some View {
        Section {
            if store.pluginRepositories.isEmpty {
                Text("No plugin repositories installed yet. Paste a Nuvio plugin manifest URL above or import a Nuvio backup.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .listRowBackground(store.theme.elevated)
            } else {
                ForEach(store.pluginRepositories) { repo in
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(repo.name)
                                .font(.headline)
                            Text("Version \(repo.version) • \(repo.providers.count) providers")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(repo.manifestURL)
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }

                        Spacer()

                        Button {
                            Task {
                                try? await store.refreshPluginRepository(repo)
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(store.theme.accent)
                        }
                        .buttonStyle(.borderless)

                        Button(role: .destructive) {
                            store.removePluginRepository(repo)
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.red)
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(store.theme.elevated)
                }
            }
        } header: {
            Text("INSTALLED REPOSITORIES")
        }
    }

    // MARK: - Providers

    private var providersSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                Text("Run providers against a title of your choice, the same way a source search does.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Button {
                    showTestAllSheet = true
                } label: {
                    Text("Test providers")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(store.theme.accent)
                .disabled(allProviders.isEmpty)
            }
            .padding(.vertical, 4)
            .listRowBackground(store.theme.elevated)

            if !store.pluginRepositories.isEmpty {
                TextField("Filter providers…", text: $providerSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .listRowBackground(store.theme.elevated)
            }

            ForEach(allProviders) { provider in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "puzzlepiece.extension.fill")
                            .font(.title3)
                            .foregroundStyle(store.theme.accent)
                            .frame(width: 34, height: 34)
                            .background(store.theme.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(provider.repoName)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.8))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.white.opacity(0.12), in: Capsule())
                            }
                            Text(provider.name)
                                .font(.subheadline.weight(.bold))
                            Text(provider.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }

                        Spacer()

                        Button {
                            configProvider = provider
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.subheadline)
                                .foregroundStyle(store.theme.accent)
                        }
                        .buttonStyle(.borderless)

                        Toggle("", isOn: Binding(
                            get: { provider.enabled },
                            set: { store.setPluginProviderEnabled(provider, enabled: $0) }
                        ))
                        .labelsHidden()
                        .tint(store.theme.accent)
                    }

                    HStack {
                        Text(provider.supportedTypes.joined(separator: " | "))
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("v\(provider.version)")
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        testSingleProvider(provider)
                    } label: {
                        HStack {
                            if testingSingleId == provider.id {
                                ProgressView()
                                    .tint(.white)
                            }
                            Text(testingSingleId == provider.id ? "Testing…" : "Test Provider")
                                .font(.caption.weight(.semibold))
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(store.theme.accent)
                    .disabled(testingSingleId == provider.id)
                }
                .padding(.vertical, 6)
                .listRowBackground(store.theme.elevated)
            }
        } header: {
            Text("PROVIDERS")
        }
    }

    // MARK: - Sheets & Actions

    private var testProvidersSheet: some View {
        NavigationStack {
            Form {
                Section("Test Target") {
                    TextField("Title", text: $testAllTitle)
                    TextField("TMDB ID (e.g. 414906)", text: $testAllTMDBId)
                    Picker("Type", selection: $testAllType) {
                        Text("Movie").tag("movie")
                        Text("TV / Series").tag("tv")
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Button {
                        runAllProvidersTest()
                    } label: {
                        HStack {
                            if isTestingProviders { ProgressView() }
                            Text(isTestingProviders ? "Running Enabled Providers…" : "Run Test")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(isTestingProviders || testAllTMDBId.trimmingCharacters(in: .whitespaces).isEmpty)
                }

                if !testResults.isEmpty {
                    Section("Results") {
                        ForEach(testResults, id: \.provider) { row in
                            HStack {
                                Text(row.provider)
                                Spacer()
                                Text("\(row.count) streams")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(row.count > 0 ? store.theme.accent : .secondary)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Test Providers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { showTestAllSheet = false }
                }
            }
        }
    }

    private func providerConfigSheet(_ provider: PluginProvider) -> some View {
        NavigationStack {
            List {
                Section("Details") {
                    LabeledContent("Name", value: provider.name)
                    LabeledContent("Repository", value: provider.repoName)
                    LabeledContent("Version", value: provider.version)
                    LabeledContent("Types", value: provider.supportedTypes.joined(separator: ", "))
                }
                Section("Script URL") {
                    Text(provider.scriptURL)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                }
            }
            .navigationTitle(provider.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { configProvider = nil }
                }
            }
        }
    }

    private func installRepo() {
        let raw = manifestURLInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        isInstalling = true
        installError = nil
        installSuccess = nil
        Task {
            do {
                let repo = try await store.installPluginRepository(url: raw)
                manifestURLInput = ""
                installSuccess = "Installed \(repo.name) (\(repo.providers.count) providers)."
            } catch {
                installError = "Could not install repository: \(error.localizedDescription)"
            }
            isInstalling = false
        }
    }

    private func testSingleProvider(_ provider: PluginProvider) {
        testingSingleId = provider.id
        Task {
            let found = await PluginRuntimeService.shared.executeProvider(
                provider,
                tmdbId: "414906",
                mediaType: provider.supportedTypes.contains("movie") ? "movie" : "tv",
                season: nil,
                episode: nil
            )
            testingSingleId = nil
            singleTestAlert = "\(provider.name) returned \(found.count) stream(s) for The Batman (TMDB 414906)."
        }
    }

    private func runAllProvidersTest() {
        isTestingProviders = true
        testResults = []
        let enabled = store.pluginRepositories.flatMap(\.providers).filter(\.enabled)
        let targetId = testAllTMDBId.trimmingCharacters(in: .whitespacesAndNewlines)
        let targetType = testAllType
        Task {
            var rows: [(provider: String, count: Int)] = []
            await withTaskGroup(of: (String, Int).self) { group in
                for p in enabled {
                    group.addTask {
                        let res = await PluginRuntimeService.shared.executeProvider(
                            p,
                            tmdbId: targetId,
                            mediaType: targetType,
                            season: targetType == "tv" ? 1 : nil,
                            episode: targetType == "tv" ? 1 : nil
                        )
                        return (p.name, res.count)
                    }
                }
                for await pair in group {
                    rows.append((pair.0, pair.1))
                }
            }
            testResults = rows.sorted { $0.count > $1.count }
            isTestingProviders = false
        }
    }
}
