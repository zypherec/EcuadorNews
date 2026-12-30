import SwiftUI

struct TodayFeedView: View {
    @Environment(NewsStore.self) private var store

    let isSplitMode: Bool
    let onSelectStory: (Story) -> Void
    let onSelectXPulseTopic: (XPulseTopic) -> Void
    let onOpenBriefing: () -> Void
    let onOpenQuito: () -> Void
    let onOpenSettings: () -> Void

    @State private var isSearching = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        @Bindable var bindableStore = store
        let stories = store.filteredStories

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                // Apple News Today Masthead (compact top spacing, no wasted drawer gap)
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 0) {
                            Text("Ecuador")
                                .font(.system(size: 29, weight: .black))
                            Text("News")
                                .font(.system(size: 29, weight: .black))
                                .foregroundStyle(EditorialTheme.crimson)
                        }
                        HStack(spacing: 6) {
                            Text(EditorialDateFormatter.todayHeaderEC())
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            Text("·")
                                .font(.caption)
                                .foregroundStyle(.tertiary)

                            Menu {
                                ForEach(store.availableRegions, id: \.self) { region in
                                    Button {
                                        withAnimation(.snappy(duration: 0.2)) {
                                            store.selectedRegion = region
                                        }
                                    } label: {
                                        if store.selectedRegion == region {
                                            Label(region, systemImage: "checkmark")
                                        } else {
                                            Text(region)
                                        }
                                    }
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "mappin.and.ellipse")
                                        .font(.system(size: 10, weight: .bold))
                                    Text(store.selectedRegion)
                                        .font(.caption.weight(.bold))
                                        .lineLimit(1)
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 8.5, weight: .bold))
                                }
                                .foregroundStyle(store.selectedRegion == "Todo Ecuador" ? .secondary : EditorialTheme.crimson)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(
                                    store.selectedRegion == "Todo Ecuador" ? EditorialTheme.cardSurface : EditorialTheme.crimsonSoft,
                                    in: Capsule()
                                )
                            }
                        }
                    }

                    Spacer(minLength: 4)

                    Button {
                        withAnimation(.snappy(duration: 0.22)) {
                            isSearching.toggle()
                            if isSearching {
                                searchFocused = true
                            } else {
                                store.searchText = ""
                                searchFocused = false
                            }
                        }
                    } label: {
                        Image(systemName: isSearching ? "xmark" : "magnifyingglass")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(isSearching ? EditorialTheme.crimson : .primary)
                            .frame(width: 34, height: 34)
                            .background(EditorialTheme.cardSurface, in: Circle())
                    }
                    .buttonStyle(.plain)

                    Button(action: onOpenSettings) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 34, height: 34)
                            .background(EditorialTheme.cardSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 8)

                // On-demand sleek inline search bar
                if isSearching {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        TextField("Buscar noticias, ciudades o medios", text: $bindableStore.searchText)
                            .font(.subheadline)
                            .focused($searchFocused)
                            .submitLabel(.search)
                        if !store.searchText.isEmpty {
                            Button {
                                store.searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .transition(.move(edge: .top).combined(with: .opacity))
                }

                // Bento 2-in-1 Daily Pulse Row: Quito (Clima + EV/Placa) | Briefing IA
                if store.searchText.isEmpty {
                    dailyBentoRow

                    // Clean 2-mode Portada Selector: Principales | Pulso 𝕏
                    Picker("Modo de portada", selection: $bindableStore.portadaDisplayMode) {
                        Text("Principales").tag(PortadaDisplayMode.news)
                        Text("Pulso 𝕏").tag(PortadaDisplayMode.xPulse)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: store.portadaDisplayMode) { _, _ in
                        store.selectedStoryID = nil
                        store.selectedXPulseTopicID = nil
                    }
                }

                if store.searchText.isEmpty && store.portadaDisplayMode == .xPulse {
                    xPulseContent
                } else {
                    principalesContent(stories: stories)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Portada")
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            await store.refresh()
            await OpenMeteoService.shared.refreshIfNeeded(
                for: QuitoLocationService.shared.currentCoordinate,
                force: true
            )
        }
    }

    @ViewBuilder
    private func principalesContent(stories: [Story]) -> some View {
        HStack(spacing: 8) {
            Text(store.searchText.isEmpty ? "NOTICIAS PRINCIPALES" : "RESULTADOS DE BÚSQUEDA")
                .font(.caption.weight(.heavy))
                .tracking(0.8)
                .foregroundStyle(EditorialTheme.crimson)
            Spacer()

            if !store.readStoryIDs.isEmpty {
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        store.hideReadStories.toggle()
                    }
                } label: {
                    Label(
                        store.hideReadStories ? "Solo nuevas" : "Ocultar leídas",
                        systemImage: store.hideReadStories ? "line.3.horizontal.decrease.circle.fill" : "eye.slash"
                    )
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(store.hideReadStories ? .white : .secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        store.hideReadStories ? EditorialTheme.crimson : EditorialTheme.cardSurface,
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
            } else if !store.generatedAtLabel.isEmpty {
                Text("Act. \(store.generatedAtLabel)")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.top, 2)

        if let hero = stories.first {
            Button {
                onSelectStory(hero)
            } label: {
                HeroStoryCard(
                    story: hero,
                    isSelected: isSplitMode && store.selectedStory?.storyId == hero.storyId,
                    isSplitMode: isSplitMode,
                    isRead: store.isRead(hero.storyId)
                )
            }
            .buttonStyle(.plain)

            ForEach(Array(stories.dropFirst())) { story in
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
        } else if store.hideReadStories {
            VStack(spacing: 12) {
                ContentUnavailableView(
                    "Estás al día",
                    systemImage: "checkmark.seal.fill",
                    description: Text("Ya leíste todas las noticias de esta sección.")
                )
                Button("Mostrar historias leídas") {
                    withAnimation(.snappy) { store.hideReadStories = false }
                }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(EditorialTheme.crimson)
            }
            .padding(.top, 28)
        } else {
            VStack(spacing: 12) {
                ContentUnavailableView(
                    "Sin resultados",
                    systemImage: "newspaper",
                    description: Text("No hay noticias que coincidan con el filtro actual.")
                )
                if store.selectedRegion != "Todo Ecuador" {
                    Button("Ver todo Ecuador") {
                        withAnimation(.snappy) {
                            store.selectedRegion = "Todo Ecuador"
                        }
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(EditorialTheme.crimson)
                }
            }
            .padding(.top, 36)
        }
    }

    @ViewBuilder
    private var xPulseContent: some View {
        if let feed = store.xPulseFeed {
            let pulse = feed.resolvedPulse
            let topics = feed.resolvedTopics
            let quitoTrafficNote = pulse.quitoTrafficSummary
                ?? (store.effectiveQuitoTrafficAlerts.isEmpty
                    ? nil
                    : "\(store.effectiveQuitoTrafficAlerts.count) reportes viales activos en Quito")

            // 1. Editorial Synthesis Card ("Ahora en 𝕏 · Ecuador")
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(EditorialTheme.crimson)
                            .frame(width: 7, height: 7)
                        Text("AHORA EN 𝕏 · ECUADOR")
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(0.8)
                            .foregroundStyle(.white.opacity(0.90))
                    }
                    Spacer()
                    if !feed.updatedHourLabel.isEmpty {
                        Text(feed.updatedHourLabel)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }

                Text(pulse.headline)
                    .font(EditorialTheme.serifTitle(18, weight: .bold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)

                Text(pulse.summary)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.82))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [
                        Color(red: 0.10, green: 0.10, blue: 0.12),
                        Color(red: 0.16, green: 0.16, blue: 0.19),
                        Color(red: 0.25, green: 0.08, blue: 0.14),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .shadow(color: .black.opacity(0.14), radius: 10, y: 4)

            // 2. Compact Quito Traffic Radar Bridge (links straight to Quito map!)
            if let quitoTrafficNote, !quitoTrafficNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button(action: onOpenQuito) {
                    HStack(spacing: 11) {
                        Image(systemName: "car.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.blue)
                            .frame(width: 34, height: 34)
                            .background(Color.blue.opacity(0.13), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Tráfico Quito · AMT")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                            Text(quitoTrafficNote)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: 4)

                        Text("Mapa ›")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.blue)
                    }
                    .padding(12)
                    .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            // 3. Curated Grouped Topics
            HStack {
                Text("TEMAS EN CONVERSACIÓN")
                    .font(.caption.weight(.heavy))
                    .tracking(0.8)
                    .foregroundStyle(EditorialTheme.crimson)
                Spacer()
                Text("\(topics.count) historias")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.top, 2)

            ForEach(topics) { topic in
                xPulseTopicCard(topic)
            }
        } else {
            ContentUnavailableView(
                "Pulso 𝕏 no disponible",
                systemImage: "waveform.path.ecg",
                description: Text("Desliza hacia abajo para actualizar las tendencias de Ecuador.")
            )
            .padding(.top, 36)
        }
    }

    private func xPulseTopicCard(_ topic: XPulseTopic) -> some View {
        let isSelected = isSplitMode && store.selectedXPulseTopicID == topic.id
        let handles = store.xHandles(for: topic)
        let sourceCount = max(1, topic.postIds.count)

        return Button {
            onSelectXPulseTopic(topic)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if topic.isUrgent {
                        Text("EN VIVO")
                            .font(.system(size: 9.5, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(EditorialTheme.crimson, in: Capsule())
                    } else if topic.isHigh {
                        Text("Destacado")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.orange.opacity(0.14), in: Capsule())
                    } else {
                        Text(topic.displayCategory)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                    }

                    Text("\(topic.displayCity) · \(topic.relativeTimeText)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text("\(sourceCount) \(sourceCount == 1 ? "fuente" : "fuentes")")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(topic.title)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(topic.summary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let imgURL = topic.resolvedImageURL {
                        Color.clear
                            .frame(width: 72, height: 72)
                            .overlay {
                                AsyncImage(url: imgURL) { phase in
                                    if case .success(let image) = phase {
                                        image.resizable().scaledToFill()
                                    } else {
                                        EditorialTheme.categoryGradient(for: topic.displayCategory)
                                    }
                                }
                            }
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                    }
                }

                if let pulse = topic.communityPulse, !pulse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text("\(Text("En conversación: ").fontWeight(.bold).foregroundStyle(.primary))\(Text(pulse).foregroundStyle(.secondary))")
                        .font(.caption2)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(EditorialTheme.pageBackground, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }

                HStack {
                    Text(handles.isEmpty ? topic.displayCategory : handles.joined(separator: " · "))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text("Ver fuentes ›")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(EditorialTheme.crimson)
                }
            }
            .padding(14)
            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isSelected ? EditorialTheme.crimson : Color.primary.opacity(0.06), lineWidth: isSelected ? 2 : 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    private var dailyBentoRow: some View {
        let weather = OpenMeteoService.shared.snapshot
        let sectorName = QuitoLocationService.shared.locationLabel.components(separatedBy: ",").first ?? "Quito"
        let pico = PicoYPlacaEngine.shared.evaluate()

        return HStack(spacing: 10) {
            // Left Bento Tile: Quito GPS Weather + EV / Pico y Placa
            Button(action: onOpenQuito) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        let weatherSymbol = weather?.symbolName ?? "cloud.sun.fill"
                        let isMonochromeCloud = weatherSymbol == "cloud.fill" || weatherSymbol == "cloud.fog.fill" || weatherSymbol == "smoke.fill"
                        Image(systemName: weatherSymbol)
                            .symbolRenderingMode(isMonochromeCloud ? .hierarchical : .multicolor)
                            .foregroundStyle(isMonochromeCloud ? Color.blue : Color.primary)
                            .font(.system(size: 16))

                        Text(weather.map { "\(Int(round($0.temperatureC)))°C" } ?? "Quito")
                            .font(.system(size: 15, weight: .black))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        Spacer(minLength: 2)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.tertiary)
                    }

                    Text(
                        weather.map {
                            $0.currentRainProbability >= 40
                                ? "\(sectorName) · Lluvia \($0.currentRainProbability)%"
                                : "\(sectorName) · \($0.conditionLabel)"
                        } ?? "Actualizando clima..."
                    )
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle((weather?.currentRainProbability ?? 0) >= 50 ? .blue : .secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.88)

                    Text(
                        pico.isUserExemptEV
                            ? "⚡ EV libre"
                            : (pico.isUserRestrictedToday ? "Placa \(PicoYPlacaEngine.shared.plateDigit): Hoy" : "Placa \(PicoYPlacaEngine.shared.plateDigit): Libre")
                    )
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(pico.isUserRestrictedToday ? EditorialTheme.crimson : .green)
                    .lineLimit(1)
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            // Right Bento Tile: Briefing IA (compact, zero truncation, symmetrical with Quito tile)
            if let briefing = store.briefing {
                Button(action: onOpenBriefing) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 19, height: 19)
                                .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                            Text("Briefing")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)

                            Text("\(briefing.resolvedReadingMinutes)m")
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(EditorialTheme.crimson)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(EditorialTheme.crimsonSoft, in: Capsule())

                            Spacer(minLength: 2)

                            Image(systemName: "chevron.right")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(EditorialTheme.crimson)
                        }

                        Text("\(briefing.editionTitle) lista")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.9)

                        Text("\(briefing.highlights.count) claves del día")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.primary.opacity(0.05), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
