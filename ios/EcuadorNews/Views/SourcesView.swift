import SwiftUI

struct SourcesView: View {
    @Environment(NewsStore.self) private var store
    var isSplitMode: Bool = false
    var onSelectSourceCompact: ((NewsSourceStatus) -> Void)? = nil
    let onSelectStory: (Story) -> Void

    @State private var selectedSourceInSplit: NewsSourceStatus?
    @State private var showAddSheet = false
    @State private var showTokenSheet = false
    @State private var sourcePendingDelete: NewsSourceStatus?

    private var enabledCount: Int {
        store.sources.filter(\.enabled).count
    }

    var body: some View {
        Group {
            if isSplitMode, let activeSource = selectedSourceInSplit {
                SourceStoriesListView(
                    source: activeSource,
                    isSplitMode: true,
                    onBackInSplit: {
                        withAnimation(.snappy(duration: 0.2)) {
                            selectedSourceInSplit = nil
                        }
                    },
                    onSelectStory: onSelectStory
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        sourcesCatalogContent
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 28)
                }
                .refreshable {
                    await store.refresh()
                }
            }
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Fuentes")
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showAddSheet) {
            AddSourceSheetView()
        }
        .sheet(isPresented: $showTokenSheet) {
            GitHubTokenSheetView()
        }
        .confirmationDialog(
            "¿Eliminar fuente del bot?",
            isPresented: Binding(
                get: { sourcePendingDelete != nil },
                set: { if !$0 { sourcePendingDelete = nil } }
            ),
            presenting: sourcePendingDelete
        ) { target in
            Button("Eliminar '\(target.name)' en GitHub", role: .destructive) {
                Task { await store.deleteCloudSource(target) }
            }
            Button("Cancelar", role: .cancel) {}
        } message: { target in
            Text("Se quitará '\(target.name)' de bot/config/sources.json en GitHub y el bot dejará de recogerla en la nube.")
        }
    }

    // MARK: - Main Sources Catalog

    @ViewBuilder
    private var sourcesCatalogContent: some View {
        // Header
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    Text("Fuentes")
                        .font(.system(size: 29, weight: .black))
                    Text(" EC")
                        .font(.system(size: 29, weight: .black))
                        .foregroundStyle(EditorialTheme.crimson)
                }
                Text("\(enabledCount) de \(store.sources.count) medios activos en la nube")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            if store.hasGitHubToken {
                Button {
                    Task { await store.triggerCloudBotNow() }
                } label: {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 34, height: 34)
                        .background(EditorialTheme.cardSurface, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(store.isSyncingSources)
            }

            Button {
                if store.hasGitHubToken {
                    showAddSheet = true
                } else {
                    showTokenSheet = true
                }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(EditorialTheme.crimson, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)

        // Cloud Sync Status / Token Connection Card
        if !store.hasGitHubToken {
            Button {
                showTokenSheet = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "icloud.and.arrow.up.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Conectar automatización GitHub")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                        Text("Agrega o pausa medios desde tu iPhone y el bot en la nube se actualiza solo.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(EditorialTheme.crimson)
                }
                .padding(13)
                .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(EditorialTheme.crimson.opacity(0.22), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }

        if store.isSyncingSources {
            HStack(spacing: 10) {
                ProgressView()
                    .tint(EditorialTheme.crimson)
                Text("Sincronizando con GitHub y disparando el bot...")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(12)
            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }

        if let banner = store.sourcesSyncBanner {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                Text(banner)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(12)
            .background(Color.green.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }

        if let err = store.sourcesSyncError {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(EditorialTheme.crimson)
                Text(err)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer()
            }
            .padding(12)
            .background(EditorialTheme.crimsonSoft, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }

        // Section Label
        HStack {
            Text("MEDIOS MONITORIZADOS")
                .font(.caption.weight(.heavy))
                .tracking(0.8)
                .foregroundStyle(EditorialTheme.crimson)
            Spacer()
            Text("Toca para filtrar")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.top, 2)

        // Sources Cards
        ForEach(store.sources) { source in
            sourceRowCard(source)
        }
    }

    @ViewBuilder
    private func sourceRowCard(_ source: NewsSourceStatus) -> some View {
        let matchedCount = max(source.storiesCount, store.stories(forSource: source).count)

        HStack(spacing: 12) {
            Button {
                if isSplitMode {
                    withAnimation(.snappy(duration: 0.2)) {
                        selectedSourceInSplit = source
                    }
                } else {
                    onSelectSourceCompact?(source)
                }
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(!source.enabled ? Color.secondary.opacity(0.4) : (source.ok ? Color.green : Color.orange))
                            .frame(width: 7, height: 7)

                        PublisherMasthead(sourceName: source.name, fontSize: 12.5)
                    }

                    HStack(spacing: 5) {
                        Text(source.region.replacingOccurrences(of: " / Nacional", with: ""))
                        Text("·")
                        Text(source.typeBadge)
                        if matchedCount > 0 {
                            Text("·")
                            Text("\(matchedCount) notas")
                                .fontWeight(.semibold)
                                .foregroundStyle(.primary)
                        }
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                    if !source.cleanDomain.isEmpty {
                        Text(source.cleanDomain)
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if store.hasGitHubToken {
                Toggle(
                    "",
                    isOn: Binding(
                        get: { source.enabled },
                        set: { newValue in
                            Task { await store.toggleCloudSource(source, enabled: newValue) }
                        }
                    )
                )
                .labelsHidden()
                .tint(EditorialTheme.crimson)
                .disabled(store.isSyncingSources)
            } else {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(13)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
        .opacity(source.enabled ? 1.0 : 0.60)
        .contextMenu {
            Button {
                if isSplitMode {
                    withAnimation(.snappy) { selectedSourceInSplit = source }
                } else {
                    onSelectSourceCompact?(source)
                }
            } label: {
                Label("Ver noticias de \(source.name)", systemImage: "newspaper")
            }

            if store.hasGitHubToken {
                Button {
                    Task { await store.toggleCloudSource(source, enabled: !source.enabled) }
                } label: {
                    Label(source.enabled ? "Pausar en el bot" : "Reactivar en el bot", systemImage: source.enabled ? "pause.circle" : "play.circle")
                }

                Button(role: .destructive) {
                    sourcePendingDelete = source
                } label: {
                    Label("Eliminar fuente del bot", systemImage: "trash")
                }
            }
        }
    }

}

// MARK: - Filtered Stories for a Single Source (Native NavigationStack push on 5.4" + Pinned Back on 7.6")

struct SourceStoriesListView: View {
    @Environment(NewsStore.self) private var store
    let source: NewsSourceStatus
    var isSplitMode: Bool = false
    var onBackInSplit: (() -> Void)? = nil
    let onSelectStory: (Story) -> Void

    var body: some View {
        let items = store.stories(forSource: source)

        VStack(spacing: 0) {
            if isSplitMode {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Button {
                            onBackInSplit?()
                        } label: {
                            Label("Fuentes", systemImage: "chevron.left")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(EditorialTheme.crimson, in: Capsule())
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Text("\(items.count) noticias")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(EditorialTheme.cardSurface, in: Capsule())
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(source.name)
                            .font(.system(size: 24, weight: .black))
                        Text("\(source.region.replacingOccurrences(of: " / Nacional", with: "")) · \(source.typeBadge) · \(source.cleanDomain)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 12)
                .background(EditorialTheme.pageBackground)

                Divider()
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    if !isSplitMode {
                        HStack {
                            Text("\(source.region.replacingOccurrences(of: " / Nacional", with: "")) · \(source.typeBadge)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("\(items.count) noticias")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(EditorialTheme.crimson)
                        }
                        .padding(.bottom, 2)
                    }

                    if items.isEmpty {
                        ContentUnavailableView(
                            "Sin noticias recientes",
                            systemImage: "newspaper",
                            description: Text("Aún no hay historias recientes de \(source.name) en la edición actual.")
                        )
                        .padding(.top, 40)
                    } else {
                        ForEach(items) { story in
                            Button {
                                onSelectStory(story)
                            } label: {
                                VisualStoryRowCard(
                                    story: story,
                                    isSelected: isSplitMode && store.selectedStory?.storyId == story.storyId,
                                    isRead: store.isRead(story.storyId)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .id(source.id)
            .refreshable {
                await store.refresh()
            }
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle(source.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isSplitMode ? .hidden : .visible, for: .navigationBar)
    }
}

// MARK: - Add New Cloud Source Sheet

private struct AddSourceSheetView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var rawInput: String = ""
    @State private var region: String = "Nacional"
    @State private var mode: SourceInputMode = .auto
    @State private var localError: String?

    private let regions = ["Nacional", "Quito", "Guayaquil", "Cuenca", "Manabí", "Esmeraldas", "Otra"]

    private var previewItem: GitHubSourceConfigItem? {
        try? GitHubSourcesSyncService.buildSourceItem(
            name: name,
            rawInput: rawInput,
            region: region,
            mode: mode
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Nuevo medio de Ecuador") {
                    TextField("Nombre (ej. Diario Extra)", text: $name)
                    TextField("Dominio o URL RSS (ej. extra.ec)", text: $rawInput)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Picker("Tipo de lectura", selection: $mode) {
                        ForEach(SourceInputMode.allCases) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }

                    Picker("Región", selection: $region) {
                        ForEach(regions, id: \.self) { r in
                            Text(r).tag(r)
                        }
                    }
                }

                if let preview = previewItem {
                    Section("Vista previa para el bot en GitHub") {
                        LabeledContent("ID", value: preview.id)
                        LabeledContent("Tipo", value: preview.type == "rss" ? "RSS directo" : "Google News (EC)")
                        Text(preview.url)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                if let localError {
                    Section {
                        Text(localError)
                            .font(.caption)
                            .foregroundStyle(EditorialTheme.crimson)
                    }
                }

                Section {
                    Button {
                        Task {
                            localError = nil
                            let ok = await store.addCloudSource(
                                name: name,
                                rawInput: rawInput,
                                region: region,
                                mode: mode
                            )
                            if ok {
                                dismiss()
                            } else {
                                localError = store.sourcesSyncError
                            }
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if store.isSyncingSources {
                                ProgressView()
                            } else {
                                Label("Guardar en la nube y ejecutar bot", systemImage: "icloud.and.arrow.up.fill")
                                    .fontWeight(.bold)
                            }
                            Spacer()
                        }
                    }
                    .foregroundStyle(EditorialTheme.crimson)
                    .disabled(store.isSyncingSources || name.trimmingCharacters(in: .whitespaces).isEmpty || rawInput.trimmingCharacters(in: .whitespaces).isEmpty)
                } footer: {
                    Text("Se actualizará bot/config/sources.json en tu repo \(store.githubRepo) y GitHub Actions empezará a recoger y resumir este medio automáticamente.")
                }
            }
            .navigationTitle("Agregar fuente")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
            }
        }
    }
}

// MARK: - One-Time Fine-Grained GitHub Token Setup Sheet

struct GitHubTokenSheetView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var tokenInput: String = ""
    @State private var repoInput: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Automatización en la nube") {
                    TextField("Repositorio (usuario/repo)", text: $repoInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("github_pat_...", text: $tokenInput)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section("Cómo crear tu token seguro (1 sola vez)") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("1. Entra a GitHub → Settings → Developer settings → Fine-grained tokens → Generate new token.")
                        Text("2. En Repository access selecciona Only select repositories → EcuadorNews.")
                        Text("3. En Permissions activa solo:\n   • Contents: Read and write\n   • Actions: Read and write")
                        Text("4. Copia el token y pégalo arriba. Se guarda cifrado en el Keychain de tu iPhone.")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }

                Section {
                    Button {
                        if !repoInput.trimmingCharacters(in: .whitespaces).isEmpty {
                            store.githubRepo = repoInput.trimmingCharacters(in: .whitespaces)
                        }
                        store.saveGitHubToken(tokenInput)
                        dismiss()
                    } label: {
                        HStack {
                            Spacer()
                            Text("Guardar en Keychain")
                                .fontWeight(.bold)
                            Spacer()
                        }
                    }
                    .foregroundStyle(EditorialTheme.crimson)
                    .disabled(tokenInput.trimmingCharacters(in: .whitespaces).isEmpty)

                    if store.hasGitHubToken {
                        Button("Desconectar token", role: .destructive) {
                            store.clearGitHubToken()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle("Conexión GitHub")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .onAppear {
                repoInput = store.githubRepo
            }
        }
    }
}
