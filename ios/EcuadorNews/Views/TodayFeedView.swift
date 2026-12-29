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

                // Category Pills with silky edge fade mask (never hard-chops text on right edge)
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

                // Compact Quito Weather (GPS) + Pico y Placa Strip
                if store.searchText.isEmpty {
                    quitoPortadaStrip
                }

                // Briefing Diario Banner
                if let briefing = store.briefing, store.searchText.isEmpty {
                    Button(action: onOpenBriefing) {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text("Briefing · \(briefing.editionTitle)")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.primary)
                                    Text("\(briefing.resolvedReadingMinutes) min")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(EditorialTheme.crimson)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(EditorialTheme.crimsonSoft, in: Capsule())
                                }
                                Text(briefing.headline)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(EditorialTheme.crimson)
                        }
                        .padding(13)
                        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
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

    private var quitoPortadaStrip: some View {
        let weather = OpenMeteoService.shared.snapshot
        let locationLabel = QuitoLocationService.shared.locationLabel
        let pico = PicoYPlacaEngine.shared.evaluate()

        return Button(action: onOpenQuito) {
            HStack(spacing: 10) {
                if let weather {
                    Image(systemName: weather.symbolName)
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 20))
                        .frame(width: 28)
                } else {
                    Image(systemName: "cloud.sun.fill")
                        .symbolRenderingMode(.multicolor)
                        .font(.system(size: 18))
                        .frame(width: 28)
                }

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        if let weather {
                            Text("\(Int(round(weather.temperatureC)))°C · \(locationLabel.components(separatedBy: ",").first ?? "Quito")")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            if let rain = weather.nextRainHint {
                                Text("·")
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                                Text(rain)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.blue)
                                    .lineLimit(1)
                            }
                        } else {
                            Text("\(locationLabel) · Clima en vivo")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                    }

                    Text(pico.stripLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(pico.isUserRestrictedToday ? EditorialTheme.crimson : .green)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                HStack(spacing: 3) {
                    Text("Quito")
                        .font(.system(size: 10, weight: .heavy))
                        .foregroundStyle(pico.isUserRestrictedToday ? EditorialTheme.crimson : .green)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            (pico.isUserRestrictedToday ? EditorialTheme.crimsonSoft : Color.green.opacity(0.13)),
                            in: Capsule()
                        )
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }
}
