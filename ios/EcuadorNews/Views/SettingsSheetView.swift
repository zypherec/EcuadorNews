import SwiftUI

struct SettingsSheetView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draftURL: String = ""
    @State private var showGitHubTokenSheet = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Fuente del Bot (JSON Feed)") {
                    TextField("https://zypherec.github.io/EcuadorNews", text: $draftURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    Button("Usar nube 24/7 (GitHub Pages)") {
                        draftURL = NewsStore.defaultCloudBaseURL
                    }
                    .foregroundStyle(EditorialTheme.crimson)

                    Button("Usar servidor local del Simulador (127.0.0.1:8787)") {
                        draftURL = NewsStore.defaultLocalBaseURL
                    }
                    .foregroundStyle(.secondary)
                }

                Section("Automatización de Fuentes (GitHub)") {
                    LabeledContent("Repositorio", value: store.githubRepo)
                    LabeledContent("Token GitHub", value: store.hasGitHubToken ? "Conectado (Keychain)" : "No configurado")
                    Button(store.hasGitHubToken ? "Actualizar o desconectar token" : "Conectar token de GitHub") {
                        showGitHubTokenSheet = true
                    }
                    .foregroundStyle(EditorialTheme.crimson)
                }

                Section("Estado actual") {
                    LabeledContent("Origen activo", value: store.lastOrigin)
                    LabeledContent("Historias cargadas", value: "\(store.stories.count)")
                    LabeledContent("Fuentes activas", value: "\(store.sources.filter(\.enabled).count)/\(store.sources.count)")
                    if !store.generatedAtLabel.isEmpty {
                        LabeledContent("Última edición", value: store.generatedAtLabel)
                    }
                    if let msg = store.statusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section {
                    Button {
                        store.feedBaseURL = draftURL
                        Task {
                            await store.refresh()
                            dismiss()
                        }
                    } label: {
                        HStack {
                            Spacer()
                            if store.isLoading {
                                ProgressView()
                            } else {
                                Text("Guardar y actualizar ahora")
                                    .fontWeight(.semibold)
                            }
                            Spacer()
                        }
                    }
                    .foregroundStyle(EditorialTheme.crimson)
                }
            }
            .navigationTitle("Configuración del Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .onAppear {
                draftURL = store.feedBaseURL
            }
            .sheet(isPresented: $showGitHubTokenSheet) {
                GitHubTokenSheetView()
            }
        }
    }
}
