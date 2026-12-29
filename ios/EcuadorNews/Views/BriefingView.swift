import SwiftUI

struct BriefingRecommendation: Identifiable {
    let id: String
    let icon: String
    let tint: Color
    let tag: String
    let title: String
    let detail: String
    let actionTab: AppTab?
}

/// Primary Briefing view:
/// - Compact (5.4"): Full vertical stack (Hero + Audio -> Para tener en cuenta -> Cifra -> Qué vigilar -> Debate)
/// - Unfolded (7.6" Left Pane): Masthead + Hero Editorial Card + Audio Player (+ quick metadata footer)
struct BriefingView: View {
    @Environment(NewsStore.self) private var store
    var isSplitMode: Bool = false
    let onSelectStory: (Story) -> Void
    var onOpenQuito: (() -> Void)? = nil
    var onOpenSettings: (() -> Void)? = nil

    @State private var audioPlayer = BriefingAudioPlayer()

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

                    if isSplitMode {
                        // Clean subtle cue on 7.6" left pane (all executive blocks live on the right pane!)
                        HStack(spacing: 10) {
                            Image(systemName: "rectangle.righthalf.inset.filled")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(EditorialTheme.crimson)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Panel ejecutivo a la derecha")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                Text("Recomendaciones del día, Cifra, Radar 48 h y Debate de medios.")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .padding(13)
                        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    } else {
                        // Compact 5.4": show the full executive digest inline vertically
                        BriefingExecutiveBlocksStack(
                            briefing: briefing,
                            onSelectStory: onSelectStory,
                            onOpenQuito: onOpenQuito
                        )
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
            await OpenMeteoService.shared.refreshIfNeeded(
                for: QuitoLocationService.shared.currentCoordinate,
                force: true
            )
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
        VStack(alignment: .leading, spacing: 15) {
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
                .font(EditorialTheme.serifTitle(isSplitMode ? 24 : 22, weight: .bold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text(briefing.intro)
                .font(isSplitMode ? .body : .subheadline)
                .foregroundStyle(.white.opacity(0.92))
                .lineSpacing(3.5)

            // Subtle edge-faded "Temas del día" chips
            let themes = briefing.resolvedThemes
            if !themes.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(themes, id: \.self) { theme in
                            Text(theme)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.16), in: Capsule())
                        }
                    }
                    .padding(.trailing, 18)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .black, location: 0.0),
                            .init(color: .black, location: 0.88),
                            .init(color: .clear, location: 1.0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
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
            .padding(12)
            .background(.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(isSplitMode ? 20 : 18)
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
}

/// Right-hand executive digest pane for Unfolded 7.6" iPhone Duo (paired next to the Crimson Hero on the left).
struct BriefingSecondaryPaneView: View {
    @Environment(NewsStore.self) private var store
    let onSelectStory: (Story) -> Void
    var onOpenQuito: (() -> Void)? = nil

    var body: some View {
        ScrollView {
            if let briefing = store.briefing {
                BriefingExecutiveBlocksStack(
                    briefing: briefing,
                    onSelectStory: onSelectStory,
                    onOpenQuito: onOpenQuito
                )
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 32)
            } else {
                ContentUnavailableView(
                    "Briefing en preparación",
                    systemImage: "sparkles",
                    description: Text("El panel ejecutivo aparecerá aquí en unos segundos.")
                )
                .padding(.top, 80)
            }
        }
        .background(EditorialTheme.pageBackground)
    }
}

/// Shared executive blocks rendered in 5.4" (below Hero) and in 7.6" (on the Right Pane).
struct BriefingExecutiveBlocksStack: View {
    @Environment(NewsStore.self) private var store
    let briefing: DailyBriefing
    let onSelectStory: (Story) -> Void
    var onOpenQuito: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            // 1. Personalized Assistant Recommendations (Weather GPS, Upcoming Holidays, Mobility/EV, Services)
            let recs = buildSmartRecommendations()
            if !recs.isEmpty {
                recommendationsCard(recs)
            }

            // 2. La Cifra del Día
            if let stat = resolvedNumberOfTheDay(from: briefing) {
                numberOfTheDayCard(stat)
            }

            // 3. Qué vigilar en 24–48 h (Clean Editorial Vertical Timeline)
            if let watchItems = briefing.whatToWatch, !watchItems.isEmpty {
                whatToWatchCard(watchItems)
            }

            // 4. El Debate del Día (Contrasting Media Angles)
            if let debate = resolvedDebateOfTheDay(from: briefing) {
                debateOfTheDayCard(debate)
            }
        }
    }

    // MARK: - 1. Para tener en cuenta hoy (Smart AI-style Personal Assistant Card)

    private func recommendationsCard(_ items: [BriefingRecommendation]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: "wand.and.stars")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(EditorialTheme.crimson)
                Text("PARA TENER EN CUENTA HOY")
                    .font(.system(size: 10.5, weight: .heavy))
                    .tracking(0.8)
                    .foregroundStyle(EditorialTheme.crimson)
                Spacer()
                Text("Personalizado")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }

            VStack(spacing: 9) {
                ForEach(items) { rec in
                    Button {
                        if rec.actionTab == .quito {
                            onOpenQuito?()
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 11) {
                            Image(systemName: rec.icon)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(rec.tint)
                                .frame(width: 32, height: 32)
                                .background(rec.tint.opacity(0.13), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(rec.tag.uppercased())
                                        .font(.system(size: 9, weight: .heavy))
                                        .tracking(0.5)
                                        .foregroundStyle(rec.tint)
                                    Spacer()
                                    if rec.actionTab != nil {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                Text(rec.title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                Text(rec.detail)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineSpacing(2)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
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

    // MARK: - 2. La Cifra del Día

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
                .frame(minWidth: 96, alignment: .leading)

                Rectangle()
                    .fill(Color.primary.opacity(0.10))
                    .frame(width: 1, height: 50)

                VStack(alignment: .leading, spacing: 3) {
                    if !stat.label.isEmpty {
                        Text(stat.label)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                    }
                    Text(stat.context)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineSpacing(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(15)
            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(EditorialTheme.crimson.opacity(0.16), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 3. Qué vigilar en 24–48 h (Clean Vertical Editorial Timeline)

    private func whatToWatchCard(_ items: [BriefingWatchItem]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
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

            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                    let isLast = idx == items.count - 1
                    let hasLink = item.storyId.flatMap { store.story(withID: $0) } != nil

                    Button {
                        if let sid = item.storyId, let story = store.story(withID: sid) {
                            store.markAsRead(sid)
                            onSelectStory(story)
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            VStack(spacing: 0) {
                                Circle()
                                    .fill(EditorialTheme.crimson)
                                    .frame(width: 9, height: 9)
                                    .padding(.top, 3)

                                if !isLast {
                                    Rectangle()
                                        .fill(EditorialTheme.crimson.opacity(0.22))
                                        .frame(width: 1.5)
                                        .frame(maxHeight: .infinity)
                                        .padding(.top, 4)
                                }
                            }
                            .frame(width: 12)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(item.when.uppercased())
                                        .font(.system(size: 9.5, weight: .heavy))
                                        .tracking(0.5)
                                        .foregroundStyle(EditorialTheme.crimson)
                                        .lineLimit(1)

                                    Spacer()

                                    if hasLink {
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(.tertiary)
                                    }
                                }

                                Text(item.title)
                                    .font(EditorialTheme.serifTitle(15, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)

                                if !item.detail.isEmpty {
                                    Text(item.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineSpacing(2.5)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .padding(.bottom, isLast ? 2 : 16)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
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

                VStack(alignment: .leading, spacing: 9) {
                    HStack(alignment: .top, spacing: 8) {
                        Circle().fill(EditorialTheme.crimson).frame(width: 7, height: 7).padding(.top, 5)
                        Text(debate.angleA)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if !debate.angleB.isEmpty {
                        HStack(alignment: .top, spacing: 8) {
                            Circle().fill(Color.blue).frame(width: 7, height: 7).padding(.top, 5)
                            Text(debate.angleB)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .tertiarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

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

    // MARK: - Smart Personal Assistant Recommendations (Real Live Signals)

    private func buildSmartRecommendations() -> [BriefingRecommendation] {
        var list: [BriefingRecommendation] = []
        let pico = PicoYPlacaEngine.shared
        let weather = OpenMeteoService.shared.snapshot
        let sector = QuitoLocationService.shared.locationLabel.components(separatedBy: ",").first ?? "Quito"

        // 1. Weather recommendation (rain / high UV / cold night)
        if let weather {
            let maxRain = weather.hourly.prefix(6).map(\.rainProbability).max() ?? 0
            if maxRain >= 50 {
                let hint = weather.nextRainHint ?? "Lluvia probable (\(maxRain)%)"
                list.append(
                    BriefingRecommendation(
                        id: "rec_rain",
                        icon: "umbrella.fill",
                        tint: .blue,
                        tag: "Clima · \(sector)",
                        title: "Lleva paraguas o chaqueta impermeable",
                        detail: "\(hint) en las próximas horas (\(Int(round(weather.temperatureC)))°C ahora). Conduce con precaución.",
                        actionTab: .quito
                    )
                )
            } else if weather.uvIndex >= 6 {
                list.append(
                    BriefingRecommendation(
                        id: "rec_uv",
                        icon: "sun.max.fill",
                        tint: .orange,
                        tag: "Radiación · \(sector)",
                        title: "Índice UV \(weather.uvCategory.label.lowercased()) (UV \(Int(round(weather.uvIndex))))",
                        detail: "Usa protector solar y gafas si sales al mediodía en \(sector).",
                        actionTab: .quito
                    )
                )
            }
        }

        // 2. Upcoming official holiday in Ecuador / Quito
        if let holiday = pico.nextUpcomingHoliday(withinDays: 45) {
            let whenTitle: String
            switch holiday.daysAway {
            case 0: whenTitle = "Hoy es feriado: \(holiday.name)"
            case 1: whenTitle = "Mañana es feriado: \(holiday.name)"
            default: whenTitle = "En \(holiday.daysAway) días: \(holiday.name)"
            }
            list.append(
                BriefingRecommendation(
                    id: "rec_holiday",
                    icon: "calendar.badge.clock",
                    tint: .purple,
                    tag: "Feriado Ecuador",
                    title: whenTitle,
                    detail: "\(holiday.dateText) — Planifica trámites y viajes con anticipación (libre circulación en Quito).",
                    actionTab: .quito
                )
            )
        }

        // 3. Mobility / Route alerts or Pico y Placa suspension
        if let alertRoute = QuitoMobilityManager.shared.activeRoutes.first(where: { $0.hasAlert }) {
            let corridor = alertRoute.matchedAlerts.first?.corridor ?? alertRoute.primaryRoadSummary
            list.append(
                BriefingRecommendation(
                    id: "rec_route",
                    icon: "car.side.fill",
                    tint: EditorialTheme.crimson,
                    tag: "Tu ruta a \(alertRoute.place.name)",
                    title: "Toma precaución en \(corridor)",
                    detail: "Tiempo estimado actual: \(alertRoute.expectedMinutes) min (\(alertRoute.severity.rawValue.lowercased())). Revisa el mapa en Quito.",
                    actionTab: .quito
                )
            )
        } else if let picoNotice = store.quitoFeed?.picoYPlacaNotice {
            list.append(
                BriefingRecommendation(
                    id: "rec_pico_notice",
                    icon: "megaphone.fill",
                    tint: .orange,
                    tag: "Movilidad Quito",
                    title: picoNotice.title,
                    detail: "Reportado por \(picoNotice.sourceName). Verifica los detalles antes de salir.",
                    actionTab: .quito
                )
            )
        } else {
            let status = pico.evaluate()
            if status.isUserRestrictedToday {
                list.append(
                    BriefingRecommendation(
                        id: "rec_pico_today",
                        icon: "exclamationmark.octagon.fill",
                        tint: EditorialTheme.crimson,
                        tag: "Pico y Placa Hoy",
                        title: status.headline,
                        detail: status.subtitle,
                        actionTab: .quito
                    )
                )
            }
        }

        return Array(list.prefix(3))
    }

    // MARK: - Smart Fallbacks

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
