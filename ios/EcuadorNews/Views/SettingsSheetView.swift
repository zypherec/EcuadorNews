import SwiftUI

struct SettingsSheetView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draftURL: String = ""
    @State private var showGitHubTokenSheet = false

    private var notifManager: BriefingNotificationManager {
        BriefingNotificationManager.shared
    }

    var body: some View {
        @Bindable var notif = notifManager

        NavigationStack {
            Form {
                // Daily Briefing Local Notifications (cost $0, 100% on-device)
                Section {
                    Toggle("Edición Mañana", isOn: $notif.morningEnabled)
                        .tint(EditorialTheme.crimson)
                        .onChange(of: notif.morningEnabled) { _, _ in
                            Task { await notifManager.applyChanges() }
                        }

                    if notif.morningEnabled {
                        DatePicker("Hora mañana", selection: $notif.morningDate, displayedComponents: .hourAndMinute)
                            .onChange(of: notif.morningDate) { _, _ in
                                Task { await notifManager.applyChanges() }
                            }
                    }

                    Toggle("Edición Noche", isOn: $notif.eveningEnabled)
                        .tint(EditorialTheme.crimson)
                        .onChange(of: notif.eveningEnabled) { _, _ in
                            Task { await notifManager.applyChanges() }
                        }

                    if notif.eveningEnabled {
                        DatePicker("Hora noche", selection: $notif.eveningDate, displayedComponents: .hourAndMinute)
                            .onChange(of: notif.eveningDate) { _, _ in
                                Task { await notifManager.applyChanges() }
                            }
                    }

                    Button {
                        Task { await notifManager.scheduleTestNotification() }
                    } label: {
                        Label("Probar notificación (en 5 seg)", systemImage: "bell.badge")
                    }
                    .foregroundStyle(EditorialTheme.crimson)

                    if let msg = notifManager.feedbackMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(notifManager.permissionDenied ? EditorialTheme.crimson : .secondary)
                    }
                } header: {
                    Text("Recordatorios del Briefing")
                } footer: {
                    Text("Notificaciones locales en tu iPhone Duo. Al tocarlas te llevan directo al Briefing del día.")
                }

                // Read History Controls
                Section("Historial de lectura") {
                    LabeledContent("Historias leídas", value: "\(store.readStoryIDs.count)")
                    Button("Marcar todas como leídas") {
                        store.markAllVisibleAsRead()
                    }
                    .foregroundStyle(.primary)

                    if !store.readStoryIDs.isEmpty {
                        Button("Restablecer historial de leídas", role: .destructive) {
                            store.clearReadHistory()
                        }
                    }
                }

                // Feed Source URL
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
            .navigationTitle("Ajustes")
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
