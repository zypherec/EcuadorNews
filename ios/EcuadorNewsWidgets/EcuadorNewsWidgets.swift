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

                Text(entry.topStory.title)
                    .font(.system(size: 13.5, weight: .bold, design: .serif))
                    .foregroundStyle(.white)
                    .lineLimit(3)
                    .minimumScaleFactor(0.9)
            }
            .padding(13)
        }
        .widgetURL(entry.topStory.deepLinkURL)
        .containerBackground(for: .widget) {
            Color.black
        }
    }

    // Medium: Flagship Apple News card (masthead + headline + Gemini summary + rounded photo)
    private var mediumPortadaView: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    HStack(spacing: 0) {
                        Text("Ecuador")
                            .font(.system(size: 13, weight: .black))
                        Text("News")
                            .font(.system(size: 13, weight: .black))
                            .foregroundStyle(widgetCrimson)
                    }

                    if entry.topStory.isBreaking {
                        Circle()
                            .fill(widgetCrimson)
                            .frame(width: 5, height: 5)
                    }

                    Spacer()

                    Text(entry.updatedTimeEC)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }

                Text(entry.topStory.title)
                    .font(.system(size: 14.5, weight: .bold, design: .serif))
                    .foregroundStyle(.primary)
                    .lineLimit(3)

                Text(entry.topStory.oneLiner)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                Spacer(minLength: 0)

                HStack(spacing: 5) {
                    Text(entry.topStory.leadSource.uppercased())
                        .font(.system(size: 9.5, weight: .heavy))
                        .foregroundStyle(.secondary)
                    Text("·")
                        .foregroundStyle(.tertiary)
                    Text("\(entry.topStory.sourcesCount) medios")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(widgetCrimson)
                }
            }

            Color.clear
                .frame(width: 112)
                .overlay {
                    backgroundPhoto(entry.heroImage)
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(14)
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

            Text(entry.topStory.title)
                .font(.system(size: 12, weight: .bold))
                .lineLimit(2)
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
        family == .systemLarge ? 5 : 3
    }

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 10 : 7) {
            // Crimson Editorial Header
            Link(destination: URL(string: "ecuadornews://briefing")!) {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(widgetCrimson, in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                    Text("Briefing · \(entry.briefing.editionLabel)")
                        .font(.system(size: 12.5, weight: .heavy))
                        .foregroundStyle(.primary)

                    Spacer()

                    Text(entry.updatedTimeEC)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }

            if family == .systemLarge {
                Text(entry.briefing.intro)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            Divider()

            VStack(alignment: .leading, spacing: family == .systemLarge ? 9 : 6) {
                ForEach(Array(entry.briefing.highlights.prefix(itemLimit).enumerated()), id: \.element.id) { idx, item in
                    Link(destination: item.deepLinkURL) {
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(idx + 1)")
                                .font(.system(size: 10, weight: .black))
                                .foregroundStyle(.white)
                                .frame(width: 18, height: 18)
                                .background(widgetCrimson, in: Circle())

                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.title)
                                    .font(.system(size: family == .systemLarge ? 13 : 11.5, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(family == .systemLarge ? 2 : 1)

                                if family == .systemLarge {
                                    Text("\(item.category.uppercased()) · \(item.sourcesCount) medios")
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(14)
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
