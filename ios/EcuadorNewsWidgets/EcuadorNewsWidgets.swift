import SwiftUI
import WidgetKit

private let widgetCrimson = Color(red: 250 / 255, green: 45 / 255, blue: 72 / 255)

// MARK: - 1. Portada Ecuador Widget (Small 5.4", Medium 5.4"/7.6", Lock Screen)

struct EcuadorPortadaWidget: Widget {
    let kind: String = "EcuadorPortadaWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EcuadorNewsTimelineProvider()) { entry in
            PortadaWidgetView(entry: entry)
        }
        .configurationDisplayName("Portada Ecuador")
        .description("La noticia #1 de Ecuador con fotografía real, actualizada cada 30 min.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

private struct PortadaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: EcuadorNewsEntry

    var body: some View {
        switch family {
        case .systemSmall:
            smallPortadaView
        case .accessoryRectangular:
            lockScreenView
        default:
            mediumPortadaView
        }
    }

    // Small: Full-bleed Apple News magazine cover for the 5.4" outer screen
    private var smallPortadaView: some View {
        ZStack(alignment: .bottomLeading) {
            backgroundPhoto(entry.heroImage)

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.18), location: 0.0),
                    .init(color: .black.opacity(0.40), location: 0.45),
                    .init(color: .black.opacity(0.92), location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    if entry.topStory.isBreaking {
                        Text("EN VIVO")
                            .font(.system(size: 8.5, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(widgetCrimson, in: Capsule())
                    }
                    Spacer()
                    Text(entry.updatedTimeEC)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                }

                Spacer()

                Text(entry.topStory.leadSource.uppercased())
                    .font(.system(size: 9, weight: .heavy))
                    .tracking(0.4)
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(1)

                Text(entry.topStory.displayWidgetHeadline)
                    .font(.system(size: 12.5, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(4)
                    .minimumScaleFactor(0.82)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
        }
        .widgetURL(entry.topStory.deepLinkURL)
        .containerBackground(for: .widget) {
            Color.black
        }
    }

    // Medium: Flagship Apple News card (masthead + complete headline + protected AI summary + crisp photo)
    private var mediumPortadaView: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    HStack(spacing: 0) {
                        Text("Ecuador")
                            .font(.system(size: 11.5, weight: .black))
                        Text("News")
                            .font(.system(size: 11.5, weight: .black))
                            .foregroundStyle(widgetCrimson)
                    }

                    if entry.topStory.isBreaking {
                        Circle()
                            .fill(widgetCrimson)
                            .frame(width: 4.5, height: 4.5)
                    }

                    Spacer(minLength: 4)

                    Text(entry.updatedTimeEC)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Text(entry.topStory.displayWidgetHeadline)
                    .font(.system(size: 13, weight: .bold, design: .serif))
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .minimumScaleFactor(0.82)
                    .fixedSize(horizontal: false, vertical: true)

                Text(entry.topStory.displayWidgetSummary)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineSpacing(0.8)
                    .lineLimit(3)
                    .minimumScaleFactor(0.84)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 2)

                HStack(spacing: 4) {
                    Text(entry.topStory.leadSource.uppercased())
                        .font(.system(size: 8.5, weight: .heavy))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text("·")
                        .font(.system(size: 8.5))
                        .foregroundStyle(.tertiary)
                    Text("\(entry.topStory.sourcesCount) medios")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(widgetCrimson)
                        .lineLimit(1)
                    if entry.topStory.isAISummary {
                        Spacer(minLength: 2)
                        HStack(spacing: 2) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 7.5, weight: .bold))
                            Text("IA")
                                .font(.system(size: 8, weight: .heavy))
                        }
                        .foregroundStyle(widgetCrimson)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1.5)
                        .background(widgetCrimson.opacity(0.12), in: Capsule())
                    }
                }
            }

            Color.clear
                .frame(width: 92)
                .overlay {
                    backgroundPhoto(entry.heroImage)
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 11)
        .widgetURL(entry.topStory.deepLinkURL)
        .containerBackground(for: .widget) {
            Color(uiColor: .secondarySystemGroupedBackground)
        }
    }

    // Lock Screen / Always-On 5.4" outer display
    private var lockScreenView: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "newspaper.fill")
                    .font(.system(size: 9, weight: .bold))
                Text("ECUADORNEWS · \(entry.topStory.sourcesCount) MEDIOS")
                    .font(.system(size: 9, weight: .heavy))
                    .lineLimit(1)
            }
            .foregroundStyle(.secondary)

            Text(entry.topStory.displayWidgetHeadline)
                .font(.system(size: 12, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.82)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(entry.topStory.deepLinkURL)
        .containerBackground(for: .widget) {
            Color.clear
        }
    }

    @ViewBuilder
    private func backgroundPhoto(_ image: UIImage?) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            LinearGradient(
                colors: [widgetCrimson, Color(red: 0.14, green: 0.12, blue: 0.24)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }
}

// MARK: - 2. Briefing Ecuador Widget (Medium 5.4", Large 7.6")

struct EcuadorBriefingWidget: Widget {
    let kind: String = "EcuadorBriefingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EcuadorNewsTimelineProvider()) { entry in
            BriefingWidgetView(entry: entry)
        }
        .configurationDisplayName("Briefing Ecuador")
        .description("Las claves del día en Ecuador resumidas para leer en un vistazo.")
        .supportedFamilies([.systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}

private struct BriefingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: EcuadorNewsEntry

    private var itemLimit: Int {
        family == .systemLarge ? 5 : 2
    }

    var body: some View {
        let items = Array(entry.briefing.highlights.prefix(itemLimit).enumerated())

        VStack(alignment: .leading, spacing: family == .systemLarge ? 7 : 6) {
            // Crimson Editorial Header
            Link(destination: URL(string: "ecuadornews://briefing")!) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 20, height: 20)
                        .background(widgetCrimson, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                    Text("Briefing · \(entry.briefing.editionLabel)")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text(entry.updatedTimeEC)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }

            Divider()

            VStack(alignment: .leading, spacing: 0) {
                ForEach(items, id: \.element.id) { idx, item in
                    Link(destination: item.deepLinkURL) {
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(idx + 1)")
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(.white)
                                .frame(width: 18, height: 18)
                                .background(widgetCrimson, in: Circle())
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.displayShortTitle)
                                    .font(.system(size: family == .systemLarge ? 12.5 : 11.5, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .lineSpacing(0.6)
                                    .lineLimit(2)
                                    .minimumScaleFactor(0.84)
                                    .fixedSize(horizontal: false, vertical: true)

                                Text("\(item.category.uppercased()) · \(item.sourcesCount) medios")
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    if idx < items.count - 1 {
                        Spacer(minLength: family == .systemLarge ? 5 : 4)
                        Divider()
                            .opacity(0.45)
                        Spacer(minLength: family == .systemLarge ? 5 : 4)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .center)

            if family == .systemLarge {
                Divider()
                    .opacity(0.45)

                Link(destination: URL(string: "ecuadornews://briefing")!) {
                    HStack(spacing: 4) {
                        if entry.briefing.generatedBy.lowercased() == "gemini" {
                            Image(systemName: "sparkles")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(widgetCrimson)
                            Text("Resumen Gemini IA")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.secondary)
                        } else {
                            Text("EcuadorNews · \(entry.briefing.highlights.count) claves")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Text("Abrir briefing ›")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(widgetCrimson)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .containerBackground(for: .widget) {
            Color(uiColor: .secondarySystemGroupedBackground)
        }
    }
}

// MARK: - Widget Bundle Entrypoint

@main
struct EcuadorNewsWidgetBundle: WidgetBundle {
    var body: some Widget {
        EcuadorPortadaWidget()
        EcuadorBriefingWidget()
    }
}
