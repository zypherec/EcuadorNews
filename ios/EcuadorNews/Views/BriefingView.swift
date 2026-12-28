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
                    // Editorial Masthead (clean & compact on both 5.4" and 7.6")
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

                    // Editorial Pulse Hero Card + Built-in Audio Briefing Player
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

                            Text("\(briefing.highlights.count) claves")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.80))
                        }

                        Text(briefing.headline)
                            .font(EditorialTheme.serifTitle(23, weight: .bold))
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

                        // Native Audio Briefing Player (AVSpeechSynthesizer in Spanish)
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
                    .shadow(color: EditorialTheme.crimson.opacity(0.24), radius: 14, y: 6)

                    // Reading Progress Strip ("Ya estás al día") — synced with global read history
                    let totalCount = max(1, briefing.highlights.count)
                    let doneCount = briefing.highlights.filter { store.isRead($0.storyId) }.count
                    let allDone = doneCount >= briefing.highlights.count && !briefing.highlights.isEmpty

                    VStack(alignment: .leading, spacing: 7) {
                        HStack {
                            Label(
                                allDone ? "Estás al día con Ecuador" : "Tu avance de lectura",
                                systemImage: allDone ? "checkmark.seal.fill" : "chart.bar.fill"
                            )
                            .font(.caption.weight(.bold))
                            .foregroundStyle(allDone ? .green : .primary)

                            Spacer()

                            Text("\(doneCount) de \(briefing.highlights.count)")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.08))
                                Capsule()
                                    .fill(allDone ? Color.green : EditorialTheme.crimson)
                                    .frame(width: geo.size.width * (Double(doneCount) / Double(totalCount)))
                            }
                        }
                        .frame(height: 5)
                        .animation(.snappy(duration: 0.3), value: doneCount)
                    }
                    .padding(13)
                    .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    // Editorial Highlight Cards
                    let filteredHighlights = displayedHighlights(from: briefing.highlights)
                    HStack {
                        Text(selectedThemeFilter == nil ? "LO IMPRESCINDIBLE HOY" : "TEMA: \(selectedThemeFilter!.uppercased())")
                            .font(.caption.weight(.heavy))
                            .tracking(0.8)
                            .foregroundStyle(EditorialTheme.crimson)
                        Spacer()
                        if selectedThemeFilter != nil {
                            Button("Ver todo") {
                                withAnimation(.snappy) { selectedThemeFilter = nil }
                            }
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                        }
                    }

                    VStack(spacing: 13) {
                        ForEach(Array(filteredHighlights.enumerated()), id: \.element.id) { index, item in
                            let fullStory = store.story(withID: item.storyId)
                            let isReviewed = store.isRead(item.storyId)
                            let isSelected = isSplitMode && store.selectedStory?.storyId == item.storyId

                            Button {
                                store.markAsRead(item.storyId)
                                if let fullStory {
                                    onSelectStory(fullStory)
                                }
                            } label: {
                                VStack(alignment: .leading, spacing: 11) {
                                    // Top Row: Photo + Number + Category + Title
                                    HStack(alignment: .top, spacing: 12) {
                                        ZStack(alignment: .topLeading) {
                                            StoryArtworkView(
                                                imageURL: fullStory?.resolvedImageURL,
                                                category: item.category
                                            )
                                            .frame(width: 80, height: 80)
                                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                            Group {
                                                if isReviewed {
                                                    Image(systemName: "checkmark")
                                                        .font(.system(size: 10, weight: .black))
                                                        .foregroundStyle(.white)
                                                        .frame(width: 22, height: 22)
                                                        .background(.green, in: Circle())
                                                } else {
                                                    Text("\(index + 1)")
                                                        .font(.caption2.weight(.black))
                                                        .foregroundStyle(.white)
                                                        .frame(width: 22, height: 22)
                                                        .background(.black.opacity(0.75), in: Circle())
                                                }
                                            }
                                            .padding(5)
                                        }

                                        VStack(alignment: .leading, spacing: 5) {
                                            HStack(spacing: 6) {
                                                if item.isBreaking {
                                                    Circle()
                                                        .fill(EditorialTheme.crimson)
                                                        .frame(width: 6, height: 6)
                                                }
                                                Text(item.categoryAndGeoLabel.uppercased())
                                                    .font(.system(size: 10, weight: .heavy))
                                                    .foregroundStyle(EditorialTheme.crimson)
                                                    .lineLimit(1)
                                                Spacer()
                                                Label("\(item.sourcesCount)", systemImage: "square.stack.3d.up.fill")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.secondary)
                                            }

                                            Text(item.title)
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(3)
                                                .multilineTextAlignment(.leading)
                                        }
                                    }

                                    // "Qué pasó"
                                    Text(item.takeaway)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineSpacing(2)
                                        .multilineTextAlignment(.leading)

                                    // Distinct "Por qué importa" editorial callout
                                    HStack(alignment: .top, spacing: 8) {
                                        RoundedRectangle(cornerRadius: 2)
                                            .fill(EditorialTheme.crimson)
                                            .frame(width: 3)

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text("POR QUÉ IMPORTA")
                                                .font(.system(size: 9.5, weight: .heavy))
                                                .tracking(0.6)
                                                .foregroundStyle(EditorialTheme.crimson)
                                            Text(item.resolvedWhyItMatters)
                                                .font(.caption)
                                                .foregroundStyle(.primary.opacity(0.90))
                                                .multilineTextAlignment(.leading)
                                        }
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(EditorialTheme.crimson.opacity(0.06), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                }
                                .padding(14)
                                .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                                        .stroke(
                                            isSelected ? EditorialTheme.crimson : Color.primary.opacity(0.06),
                                            lineWidth: isSelected ? 2 : 1
                                        )
                                )
                                .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "Briefing no disponible",
                        systemImage: "sparkles",
                        description: Text("Desliza hacia abajo para actualizar el resumen diario.")
                    )
                    .padding(.top, 60)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Briefing")
        .toolbar(.hidden, for: .navigationBar)
        .refreshable {
            await store.refresh()
        }
        .onDisappear {
            audioPlayer.stop()
        }
    }

    private func displayedHighlights(from highlights: [BriefingHighlight]) -> [BriefingHighlight] {
        guard let theme = selectedThemeFilter?.lowercased(), !theme.isEmpty else {
            return highlights
        }
        let matches = highlights.filter { hl in
            hl.category.lowercased().contains(theme)
                || theme.contains(hl.category.lowercased())
                || hl.geoTag.lowercased().contains(theme)
                || hl.title.lowercased().contains(theme)
                || hl.takeaway.lowercased().contains(theme)
        }
        return matches.isEmpty ? highlights : matches
    }
}
