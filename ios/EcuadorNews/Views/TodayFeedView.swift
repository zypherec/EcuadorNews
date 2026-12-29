import SwiftUI

struct TodayFeedView: View {
    @Environment(NewsStore.self) private var store

    let isSplitMode: Bool
    let onSelectStory: (Story) -> Void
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
                }

                // Section Title + Quick "Solo nuevas" toggle
                HStack(spacing: 8) {
                    Text(store.selectedCategory == "Todas" ? "NOTICIAS PRINCIPALES" : store.selectedCategory.uppercased())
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

                // Category Pills placed directly under NOTICIAS PRINCIPALES
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.availableCategories, id: \.self) { category in
                            let isActive = store.selectedCategory == category
                            Button {
                                withAnimation(.snappy(duration: 0.2)) {
                                    store.selectedCategory = category
                                }
                            } label: {
                                Text(category)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(isActive ? .white : .secondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(
                                        isActive ? EditorialTheme.crimson : EditorialTheme.cardSurface,
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .contentMargins(.horizontal, 16, for: .scrollContent)
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.0),
                            .init(color: .black, location: 0.90),
                            .init(color: .clear, location: 1.0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .padding(.horizontal, -16)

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
                        if store.selectedRegion != "Todo Ecuador" || store.selectedCategory != "Todas" {
                            Button("Ver todo Ecuador") {
                                withAnimation(.snappy) {
                                    store.selectedRegion = "Todo Ecuador"
                                    store.selectedCategory = "Todas"
                                }
                            }
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(EditorialTheme.crimson)
                        }
                    }
                    .padding(.top, 36)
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

    private var dailyBentoRow: some View {
        let weather = OpenMeteoService.shared.snapshot
        let sectorName = QuitoLocationService.shared.locationLabel.components(separatedBy: ",").first ?? "Quito"
        let pico = PicoYPlacaEngine.shared.evaluate()

        return HStack(spacing: 10) {
            // Left Bento Tile: Quito GPS Weather + EV / Pico y Placa
            Button(action: onOpenQuito) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: weather?.symbolName ?? "cloud.sun.fill")
                            .symbolRenderingMode(.multicolor)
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
                        } ?? "Clima GPS en vivo"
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

                        Text("\(briefing.highlights.count) claves · \(briefing.generatedBy == "gemini" ? "Gemini IA" : "Resumen")")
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
