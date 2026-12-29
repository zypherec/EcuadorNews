import SwiftUI

struct BriefingView: View {
    @Environment(NewsStore.self) private var store
    var isSplitMode: Bool = false
    let onSelectStory: (Story) -> Void
    var onOpenSettings: (() -> Void)? = nil

    @State private var audioPlayer = BriefingAudioPlayer()
    @State private var selectedThemeFilter: String? = nil

    private var notificationsActive: Bool {
        let mgr = BriefingNotificationManager.shared
        return mgr.morningEnabled || mgr.eveningEnabled
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let briefing = store.briefing {
                    mastheadRow(briefing)
                    editorialHeroCard(briefing)

                    // 1. Exclusive Block: La Cifra del Día
                    if let stat = resolvedNumberOfTheDay(from: briefing) {
                        numberOfTheDayCard(stat)
                    }

                    // 2. Smart Brevity 1-Page Executive Sheet (replaces repetitive news cards)
                    executiveSheetCard(briefing)

                    // 3. Exclusive Block: Qué vigilar en 24–48 h
                    if let watchItems = briefing.whatToWatch, !watchItems.isEmpty {
                        whatToWatchCard(watchItems)
                    }

                    // 4. Exclusive Block: El Debate del Día (multi-outlet contrast)
                    if let debate = resolvedDebateOfTheDay(from: briefing) {
                        debateOfTheDayCard(debate)
                    }
                } else {
                    ContentUnavailableView(
                        "Briefing en preparación",
                        systemImage: "sparkles",
                        description: Text("Desliza hacia abajo para cargar el resumen editorial de Ecuador.")
                    )
                    .padding(.top, 56)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Briefing IA")
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            await store.refresh()
        }
        .onDisappear {
            audioPlayer.stop()
        }
    }

    // MARK: - Masthead

    private func mastheadRow(_ briefing: DailyBriefing) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("Briefing")
                        .font(.system(size: 29, weight: .black))
                    Text("IA")
                        .font(.system(size: 29, weight: .black))
                        .foregroundStyle(EditorialTheme.crimson)
                }
                Text("\(briefing.resolvedGreeting) · \(briefing.resolvedDateHuman)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let onOpenSettings {
                Button(action: onOpenSettings) {
                    Image(systemName: notificationsActive ? "bell.badge.fill" : "bell")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(notificationsActive ? EditorialTheme.crimson : .primary)
                        .frame(width: 34, height: 34)
                        .background(EditorialTheme.cardSurface, in: Circle())
                }
                .buttonStyle(.plain)
            }

            Label(
                briefing.generatedBy == "gemini" ? "Gemini IA" : "Edición rápida",
                systemImage: "sparkles"
            )
            .font(.caption2.weight(.bold))
            .foregroundStyle(EditorialTheme.crimson)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(EditorialTheme.crimsonSoft, in: Capsule())
        }
        .padding(.top, 8)
    }

    // MARK: - Crimson Editorial Hero + Audio Briefing Player

    private func editorialHeroCard(_ briefing: DailyBriefing) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(briefing.editionTitle.uppercased())
                    .font(.system(size: 10, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(.white.opacity(0.20), in: Capsule())

                Label("\(briefing.resolvedReadingMinutes) min", systemImage: "clock.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.88))

                Spacer()

                Text("Informe ejecutivo")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.80))
            }

            Text(briefing.headline)
                .font(EditorialTheme.serifTitle(22, weight: .bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text(briefing.intro)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.92))
                .lineSpacing(3)

            // Interactive "Temas del día" chips
            let themes = briefing.resolvedThemes
            if !themes.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(themes, id: \.self) { theme in
                            let active = selectedThemeFilter == theme
                            Button {
                                withAnimation(.snappy(duration: 0.2)) {
                                    selectedThemeFilter = active ? nil : theme
                                }
                            } label: {
                                Text(theme)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(active ? EditorialTheme.crimson : .white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(
                                        active ? Color.white : Color.white.opacity(0.16),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            // Built-in Audio Briefing Player
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    Button {
                        audioPlayer.togglePlay(script: briefing.resolvedAudioScript)
                    } label: {
                        Image(systemName: audioPlayer.isPlaying && !audioPlayer.isPaused ? "pause.fill" : "play.fill")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(EditorialTheme.crimson)
                            .frame(width: 34, height: 34)
                            .background(.white, in: Circle())
                    }
                    .buttonStyle(.plain)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(
                            audioPlayer.isPlaying
                                ? (audioPlayer.isPaused ? "Briefing en pausa" : "Reproduciendo Briefing...")
                                : "Escuchar Briefing de Ecuador"
                        )
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)

                        Text(
                            audioPlayer.isPlaying
                                ? "\(Int(audioPlayer.progress * 100))% completado"
                                : "Resumen hablado en español · ~1 min"
                        )
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.78))
                    }

                    Spacer()

                    if audioPlayer.isPlaying {
                        Button {
                            audioPlayer.stop()
                        } label: {
                            Image(systemName: "stop.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white.opacity(0.9))
                                .frame(width: 28, height: 28)
                                .background(.white.opacity(0.18), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }

                if audioPlayer.isPlaying || audioPlayer.progress > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.22))
                            Capsule()
                                .fill(.white)
                                .frame(width: max(6, geo.size.width * audioPlayer.progress))
                        }
                    }
                    .frame(height: 4)
                    .animation(.linear(duration: 0.2), value: audioPlayer.progress)
                }
            }
            .padding(11)
            .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    EditorialTheme.crimson,
                    Color(red: 0.68, green: 0.08, blue: 0.23),
                    Color(red: 0.16, green: 0.08, blue: 0.20),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 24, style: .continuous)
        )
        .shadow(color: EditorialTheme.crimson.opacity(0.22), radius: 14, y: 6)
    }

    // MARK: - 1. La Cifra del Día

    private func numberOfTheDayCard(_ stat: BriefingNumberOfTheDay) -> some View {
        Button {
            if let sid = stat.storyId, let story = store.story(withID: sid) {
                store.markAsRead(sid)
                onSelectStory(story)
            }
        } label: {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("LA CIFRA DEL DÍA")
                        .font(.system(size: 9.5, weight: .heavy))
                        .tracking(0.8)
                        .foregroundStyle(EditorialTheme.crimson)

                    Text(stat.value)
                        .font(EditorialTheme.serifTitle(28, weight: .bold))
                        .foregroundStyle(.primary)
                        .minimumScaleFactor(0.75)
                        .lineLimit(1)
                }
                .frame(minWidth: 108, alignment: .leading)

                Rectangle()
                    .fill(Color.primary.opacity(0.10))
                    .frame(width: 1, height: 48)

                VStack(alignment: .leading, spacing: 3) {
                    if !stat.label.isEmpty {
                        Text(stat.label)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                    }
                    Text(stat.context)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(14)
            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(EditorialTheme.crimson.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2. Smart Brevity 1-Page Executive Sheet (Single Unified Card)

    private func executiveSheetCard(_ briefing: DailyBriefing) -> some View {
        let items = Array(displayedHighlights(from: briefing.highlights).prefix(5))
        let totalCount = max(1, items.count)
        let doneCount = items.filter { store.isRead($0.storyId) }.count
        let allDone = doneCount >= items.count && !items.isEmpty

        return VStack(alignment: .leading, spacing: 14) {
            // Sheet Header + inline reading progress
            HStack(spacing: 8) {
                Text(selectedThemeFilter == nil ? "EL DÍA EN 5 CLAVES" : "TEMA: \(selectedThemeFilter!.uppercased())")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(EditorialTheme.crimson)

                Spacer()

                if selectedThemeFilter != nil {
                    Button("Ver todo") {
                        withAnimation(.snappy) { selectedThemeFilter = nil }
                    }
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                } else {
                    Label(
                        allDone ? "Al día" : "\(doneCount)/\(items.count)",
                        systemImage: allDone ? "checkmark.seal.fill" : "circle.dotted"
                    )
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(allDone ? .green : .secondary)
                }
            }

            // Thin progress hairline
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.07))
                    Capsule()
                        .fill(allDone ? Color.green : EditorialTheme.crimson)
                        .frame(width: geo.size.width * (Double(doneCount) / Double(totalCount)))
                }
            }
            .frame(height: 3.5)
            .animation(.snappy(duration: 0.3), value: doneCount)

            // Unified Smart Brevity bullet rows (NO repeated heavy news cards)
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    let isReviewed = store.isRead(item.storyId)
                    let isSelected = isSplitMode && store.selectedStory?.storyId == item.storyId

                    Button {
                        openHighlight(item)
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(spacing: 6) {
                                Text("\(idx + 1)")
                                    .font(.system(size: 10, weight: .black))
                                    .foregroundStyle(.white)
                                    .frame(width: 19, height: 19)
                                    .background(isReviewed ? Color.green : EditorialTheme.crimson, in: Circle())

                                Text(item.categoryAndGeoLabel.uppercased())
                                    .font(.system(size: 9.5, weight: .heavy))
                                    .tracking(0.4)
                                    .foregroundStyle(EditorialTheme.crimson)

                                Spacer()

                                if isReviewed {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(.green)
                                }

                                Text("Ver fuentes ›")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(isSelected ? EditorialTheme.crimson : .secondary)
                            }

                            Text(item.displayShortTitle)
                                .font(EditorialTheme.serifTitle(16, weight: .bold))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(item.takeaway)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2.5)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)

                            HStack(alignment: .top, spacing: 5) {
                                Text("POR QUÉ IMPORTA:")
                                    .font(.system(size: 9.5, weight: .heavy))
                                    .foregroundStyle(EditorialTheme.crimson)
                                Text(item.resolvedWhyItMatters)
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.primary.opacity(0.86))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.top, 2)
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, isSelected ? 10 : 2)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? EditorialTheme.crimsonSoft.opacity(0.55) : .clear)
                        )
                    }
                    .buttonStyle(.plain)

                    if idx < items.count - 1 {
                        Divider().opacity(0.55)
                    }
                }
            }
        }
        .padding(16)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
    }

    // MARK: - 3. Qué vigilar en 24–48 h

    private func whatToWatchCard(_ items: [BriefingWatchItem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "binoculars.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(EditorialTheme.crimson)
                Text("QUÉ VIGILAR EN 24–48 H")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(EditorialTheme.crimson)
                Spacer()
            }

            VStack(spacing: 10) {
                ForEach(items) { item in
                    Button {
                        if let sid = item.storyId, let story = store.story(withID: sid) {
                            store.markAsRead(sid)
                            onSelectStory(story)
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            Text(item.when.uppercased())
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(EditorialTheme.crimson, in: Capsule())
                                .frame(minWidth: 66, alignment: .center)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                if !item.detail.isEmpty {
                                    Text(item.detail)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .lineSpacing(2)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .background(Color(uiColor: .tertiarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
    }

    // MARK: - 4. El Debate del Día (Contrasting Media Angles)

    private func debateOfTheDayCard(_ debate: BriefingDebateOfTheDay) -> some View {
        Button {
            if let sid = debate.storyId, let story = store.story(withID: sid) {
                store.markAsRead(sid)
                onSelectStory(story)
            }
        } label: {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 6) {
                    Image(systemName: "scale.3d")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(EditorialTheme.crimson)
                    Text("EL DEBATE DEL DÍA · CONTRASTE DE MEDIOS")
                        .font(.system(size: 10, weight: .heavy))
                        .tracking(0.6)
                        .foregroundStyle(EditorialTheme.crimson)
                    Spacer()
                }

                Text(debate.topic)
                    .font(EditorialTheme.serifTitle(16, weight: .bold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)

                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(EditorialTheme.crimson).frame(width: 7, height: 7).padding(.top, 5)
                        Text(debate.angleA)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                    if !debate.angleB.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(Color.blue).frame(width: 7, height: 7).padding(.top, 5)
                            Text(debate.angleB)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .tertiarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

                HStack {
                    Spacer()
                    Text("Comparar cobertura completa ›")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(EditorialTheme.crimson)
                }
            }
            .padding(16)
            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers & Smart Fallbacks

    private func openHighlight(_ item: BriefingHighlight) {
        store.markAsRead(item.storyId)
        if let matched = store.story(withID: item.storyId) {
            onSelectStory(matched)
        } else {
            let synthetic = Story(
                storyId: item.storyId,
                title: item.title,
                category: item.category,
                geoTag: item.geoTag,
                isEcuadorFocused: true,
                importanceScore: 90,
                isBreaking: item.isBreaking,
                sourcesCount: item.sourcesCount,
                publishedAt: store.briefing?.generatedAt ?? "",
                updatedAt: store.briefing?.generatedAt ?? "",
                imageUrl: nil,
                leadUrl: item.leadUrl,
                leadSource: "EcuadorNews",
                oneLiner: item.takeaway,
                bullets: [item.takeaway, item.resolvedWhyItMatters],
                summarySource: store.briefing?.generatedBy ?? "extractive",
                perspectives: nil,
                coverage: []
            )
            onSelectStory(synthetic)
        }
    }

    private func displayedHighlights(from all: [BriefingHighlight]) -> [BriefingHighlight] {
        guard let filter = selectedThemeFilter?.lowercased(), !filter.isEmpty else {
            return all
        }
        let words = filter.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init).filter { $0.count >= 3 }
        let matched = all.filter { hl in
            let blob = "\(hl.category) \(hl.geoTag) \(hl.title) \(hl.takeaway)".lowercased()
            return words.contains(where: { blob.contains($0) })
        }
        return matched.isEmpty ? all : matched
    }

    /// Uses Gemini's number_of_the_day when available, or cleanly summarizes today's multi-source reach.
    private func resolvedNumberOfTheDay(from briefing: DailyBriefing) -> BriefingNumberOfTheDay? {
        if let explicit = briefing.numberOfTheDay, !explicit.value.isEmpty {
            return explicit
        }
        guard let topMulti = store.stories.first(where: { $0.isEcuadorFocused && $0.sourcesCount >= 3 }) else {
            return nil
        }
        return BriefingNumberOfTheDay(
            value: "\(topMulti.sourcesCount) medios",
            label: "Tema más cubierto en Ecuador hoy",
            context: topMulti.oneLiner,
            storyId: topMulti.storyId
        )
    }

    /// Uses Gemini's debate_of_the_day when available, or derives it from the top story with Gemini perspectives.
    private func resolvedDebateOfTheDay(from briefing: DailyBriefing) -> BriefingDebateOfTheDay? {
        if let explicit = briefing.debateOfTheDay, !explicit.topic.isEmpty {
            return explicit
        }
        guard let contrastStory = store.stories.first(where: {
            $0.isEcuadorFocused
                && $0.perspectives?.generatedBy == "gemini"
                && ($0.perspectives?.angles.count ?? 0) >= 2
        }),
              let angles = contrastStory.perspectives?.angles,
              angles.count >= 2 else {
            return nil
        }
        return BriefingDebateOfTheDay(
            storyId: contrastStory.storyId,
            topic: contrastStory.title,
            angleA: "\(angles[0].sourceName) (\(angles[0].angleLabel)): \(angles[0].focus)",
            angleB: "\(angles[1].sourceName) (\(angles[1].angleLabel)): \(angles[1].focus)"
        )
    }
}
