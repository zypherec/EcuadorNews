import SwiftUI

struct BriefingView: View {
    @Environment(NewsStore.self) private var store
    var isSplitMode: Bool = false
    let onSelectStory: (Story) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if isSplitMode {
                    Text("Briefing")
                        .font(.system(size: 29, weight: .black))
                        .padding(.top, 4)
                }
                if let briefing = store.briefing {
                    // Crimson Editorial Header
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Label(briefing.editionTitle.uppercased(), systemImage: "sparkles")
                                .font(.caption2.weight(.heavy))
                                .tracking(0.8)
                                .foregroundStyle(.white.opacity(0.85))
                            Spacer()
                            Text(briefing.generatedBy == "gemini" ? "Gemini IA" : "Automático")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.white.opacity(0.18), in: Capsule())
                        }

                        Text(briefing.headline)
                            .font(EditorialTheme.serifTitle(24, weight: .bold))
                            .foregroundStyle(.white)

                        Text(briefing.intro)
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.92))
                            .lineSpacing(3)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        LinearGradient(
                            colors: [
                                EditorialTheme.crimson,
                                Color(red: 0.78, green: 0.09, blue: 0.24),
                                Color(red: 0.42, green: 0.06, blue: 0.14),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 24, style: .continuous)
                    )
                    .shadow(color: EditorialTheme.crimson.opacity(0.28), radius: 14, y: 6)

                    // Numbered Highlights
                    VStack(spacing: 12) {
                        ForEach(Array(briefing.highlights.enumerated()), id: \.element.id) { index, item in
                            let fullStory = store.story(withID: item.storyId)
                            Button {
                                if let fullStory {
                                    onSelectStory(fullStory)
                                }
                            } label: {
                                HStack(alignment: .center, spacing: 12) {
                                    ZStack(alignment: .topLeading) {
                                        StoryArtworkView(
                                            imageURL: fullStory?.resolvedImageURL,
                                            category: item.category
                                        )
                                        .frame(width: 74, height: 74)
                                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                                        Text("\(index + 1)")
                                            .font(.caption2.weight(.black))
                                            .foregroundStyle(.white)
                                            .frame(width: 22, height: 22)
                                            .background(.black.opacity(0.72), in: Circle())
                                            .padding(5)
                                    }

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: 6) {
                                            Text(item.category.uppercased())
                                                .font(.system(size: 10, weight: .heavy))
                                                .foregroundStyle(EditorialTheme.crimson)
                                            Text("· \(item.geoTag)")
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                        }

                                        Text(item.title)
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)

                                        Text(item.takeaway)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(12)
                                .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                                        .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                                )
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
            .padding(16)
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Briefing")
        .refreshable {
            await store.refresh()
        }
    }
}
