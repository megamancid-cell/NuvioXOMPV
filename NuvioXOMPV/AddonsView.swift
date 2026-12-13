import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct AddonsView: View {
    @EnvironmentObject private var store: NuvioXOStore

    @State private var showAddAlert: Bool = false
    @State private var showXperienceSheet: Bool = false
    @State private var showBulkImportSheet: Bool = false
    @State private var showBackupImporter: Bool = false
    @State private var newAddonURL: String = ""
    @State private var isAdding: Bool = false
    @State private var addError: String?
    @State private var importStatusMessage: String?

    var body: some View {
        List {
            Section {
                Button {
                    showXperienceSheet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "sparkles.tv.fill")
                            .font(.title3)
                            .foregroundStyle(store.theme.accent)
                            .frame(width: 36, height: 36)
                            .background(store.theme.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.isXperienceConnected ? "Xperience Profile Connected" : "Connect Xperience Profile")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("Custom home rows, Netflix/HBO/Apple TV+ collections & poster art")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Button {
                    showBackupImporter = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.down.fill")
                            .font(.title3)
                            .foregroundStyle(store.theme.accent)
                            .frame(width: 36, height: 36)
                            .background(store.theme.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Import Nuvio Backup (.json)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("Carry over addons, plugins, Live TV & hero settings in one tap")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Button {
                    showBulkImportSheet = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "text.badge.plus")
                            .font(.title3)
                            .foregroundStyle(store.theme.accent)
                            .frame(width: 36, height: 36)
                            .background(store.theme.accent.opacity(0.16), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Bulk Paste Addon URLs")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("Paste multiple manifest.json links at once")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                if let importStatusMessage {
                    Text(importStatusMessage)
                        .font(.caption)
                        .foregroundStyle(store.theme.accent)
                }
            }

            Section {
                ForEach(store.addons) { addon in
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(addon.displayTitle)
                                    .font(.headline)
                                if addon.isXperience {
                                    Text("Xperience")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(store.theme.accent.opacity(0.35), in: Capsule())
                                }
                                if let version = addon.manifest?.version {
                                    Text("v\(version)")
                                        .font(.caption2.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(store.theme.card, in: Capsule())
                                }
                            }

                            if let desc = addon.manifest?.description, !desc.isEmpty {
                                Text(desc)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            } else if let err = addon.errorMessage {
                                Text(err)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }

                        Spacer()

                        Toggle("", isOn: Binding(
                            get: { addon.enabled },
                            set: { _ in
                                Task { await store.toggleAddon(addon) }
                            }
                        ))
                        .labelsHidden()
                    }
                    .padding(.vertical, 4)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            Task { await store.removeAddon(addon) }
                        } label: {
                            Label("Remove", systemImage: "trash")
                        }
                    }
                }
            } header: {
                Text("Installed Addons")
            } footer: {
                Text("Supports standard Stremio manifest.json, Xperience profile URLs, stremio:// links, and Nuvio config backups.")
            }

            if !store.syncedPlugins.isEmpty {
                Section("Imported Plugin Repos (\(store.syncedPlugins.count))") {
                    ForEach(store.syncedPlugins) { plugin in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(plugin.name)
                                .font(.subheadline.weight(.medium))
                            if let repo = plugin.repoUrl {
                                Text(repo)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL))
        .navigationTitle("Addons")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    newAddonURL = ""
                    addError = nil
                    showAddAlert = true
                } label: {
                    if isAdding {
                        ProgressView()
                    } else {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $showXperienceSheet) {
            XperienceConnectSheet()
                .environmentObject(store)
        }
        .sheet(isPresented: $showBulkImportSheet) {
            BulkAddonImportSheet { count in
                importStatusMessage = "Added \(count) addon(s)."
            }
            .environmentObject(store)
        }
        .sheet(isPresented: $showBackupImporter) {
            JSONDocumentPicker { result in
                switch result {
                case .success(let url):
                    Task {
                        isAdding = true
                        defer { isAdding = false }
                        do {
                            let data = try Data(contentsOf: url)
                            importStatusMessage = try await store.importNuvioBackup(data: data)
                        } catch {
                            importStatusMessage = "Backup import failed: \(error.localizedDescription)"
                        }
                    }
                case .failure(let error):
                    importStatusMessage = "Could not open file: \(error.localizedDescription)"
                }
            }
        }
        .alert("Install Stremio Addon", isPresented: $showAddAlert) {
            TextField("https://example.com/manifest.json", text: $newAddonURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("Install") {
                Task {
                    isAdding = true
                    do {
                        try await store.addAddon(url: newAddonURL)
                    } catch {
                        addError = error.localizedDescription
                    }
                    isAdding = false
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(addError ?? "Paste a Stremio addon manifest URL.")
        }
    }
}

struct BulkAddonImportSheet: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    let onImported: (Int) -> Void

    @State private var rawURLs: String = ""
    @State private var isImporting: Bool = false

    var body: some View {
        NavigationStack {
            ZStack {
                AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL)

                VStack(alignment: .leading, spacing: 14) {
                    Text("Paste one or more addon manifest URLs below (one per line or comma-separated).")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    TextEditor(text: $rawURLs)
                        .scrollContentBackground(.hidden)
                        .font(.caption.monospaced())
                        .padding(12)
                        .frame(minHeight: 180)
                        .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 14)

                    Button {
                        Task {
                            isImporting = true
                            let count = await store.bulkImportAddonURLs(rawURLs)
                            isImporting = false
                            onImported(count)
                            dismiss()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if isImporting {
                                ProgressView().tint(.black)
                            } else {
                                Text("Import All Addons")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                        .foregroundStyle(.black)
                        .padding(.vertical, 14)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(rawURLs.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isImporting)

                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle("Bulk Paste URLs")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

struct XperienceConnectSheet: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    @State private var urlInput: String = ""
    @State private var isConnecting: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL)

                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Xperience Integration", systemImage: "sparkles.tv.fill")
                            .font(.title2.bold())
                            .foregroundStyle(.white)
                        Text("Paste your signed Xperience manifest.json URL to load custom home rows, streaming service catalogs, and poster preferences.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Xperience Manifest URL")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        TextField("https://xperience-app.com/.../manifest.json", text: $urlInput)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .padding(14)
                            .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 14)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    Button {
                        Task { await connect() }
                    } label: {
                        HStack {
                            if isConnecting {
                                ProgressView().tint(.black)
                            } else {
                                Text("Connect Xperience Profile")
                                    .font(.headline)
                            }
                        }
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(urlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isConnecting)

                    Link(destination: URL(string: "https://xperience-app.com")!) {
                        Label("Open xperience-app.com to create a profile", systemImage: "arrow.up.right.square")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(store.theme.accent)
                    }

                    Spacer()
                }
                .padding(20)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                if urlInput.isEmpty {
                    urlInput = store.xperienceManifestURL
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func connect() async {
        isConnecting = true
        errorMessage = nil
        do {
            try await store.connectXperience(manifestURL: urlInput)
            dismiss()
        } catch {
            errorMessage = "Could not load Xperience manifest: \(error.localizedDescription)"
        }
        isConnecting = false
    }
}

struct PasteBackupJSONSheet: View {
    @EnvironmentObject private var store: NuvioXOStore
    @Environment(\.dismiss) private var dismiss

    let onImported: (String) -> Void

    @State private var rawJSON: String = ""
    @State private var isImporting: Bool = false
    @State private var errorMsg: String?

    var body: some View {
        NavigationStack {
            ZStack {
                AuraBackgroundView(theme: store.theme, enabled: store.dynamicBackgroundEnabled, customImageURL: store.customBackgroundImageURL)

                VStack(alignment: .leading, spacing: 14) {
                    Text("Paste the contents of your exported Nuvio backup .json file below.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    TextEditor(text: $rawJSON)
                        .scrollContentBackground(.hidden)
                        .font(.caption.monospaced())
                        .padding(12)
                        .frame(minHeight: 200)
                        .xoLiquidGlass(enabled: store.glassUIEnabled, style: store.glassStyle, cornerRadius: 14)

                    if let errorMsg {
                        Text(errorMsg)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    Button {
                        Task {
                            isImporting = true
                            errorMsg = nil
                            do {
                                let data = Data(rawJSON.utf8)
                                let summary = try await store.importNuvioBackup(data: data)
                                onImported(summary)
                                dismiss()
                            } catch {
                                errorMsg = error.localizedDescription
                            }
                            isImporting = false
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if isImporting {
                                ProgressView().tint(.black)
                            } else {
                                Text("Import Backup JSON")
                                    .font(.headline)
                            }
                            Spacer()
                        }
                        .foregroundStyle(.black)
                        .padding(.vertical, 14)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .disabled(rawJSON.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isImporting)

                    Spacer()
                }
                .padding(20)
            }
            .navigationTitle("Paste Backup JSON")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}


struct JSONDocumentPicker: UIViewControllerRepresentable {
    let onComplete: (Result<URL, Error>) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onComplete: onComplete)
    }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        var types: [UTType] = [.json, .plainText, .text, .utf8PlainText]
        if let jsonExt = UTType(filenameExtension: "json"), !types.contains(jsonExt) {
            types.insert(jsonExt, at: 0)
        }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types, asCopy: true)
        picker.allowsMultipleSelection = false
        picker.shouldShowFileExtensions = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onComplete: (Result<URL, Error>) -> Void

        init(onComplete: @escaping (Result<URL, Error>) -> Void) {
            self.onComplete = onComplete
        }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }
            onComplete(.success(url))
        }

        func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {}
    }
}
