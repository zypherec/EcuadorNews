import SwiftUI

struct HeroStoryCard: View {
    let story: Story
    let isSelected: Bool
    let isSaved: Bool
    let onToggleSave: () -> Void

    let isSplitMode: Bool

    private var cardHeight: CGFloat {
        isSplitMode ? 228 : 244
    }

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            StoryArtworkView(imageURL: story.resolvedImageURL, category: story.category)
                .frame(height: cardHeight)
                .frame(maxWidth: .infinity)

            LinearGradient(
                stops: [
                    .init(color: .black.opacity(0.12), location: 0.0),
                    .init(color: .black.opacity(0.32), location: 0.42),
                    .init(color: .black.opacity(0.92), location: 1.0),
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if story.isBreaking {
                        Text("EN VIVO")
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(EditorialTheme.crimson, in: Capsule())
                    }

                    Text(story.categoryAndGeoLabel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(.ultraThinMaterial, in: Capsule())

                    Spacer()

                    Button(action: onToggleSave) {
                        Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isSaved ? EditorialTheme.crimson : .white)
                            .frame(width: 32, height: 32)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(story.leadSource.uppercased())
                            .font(.system(size: 11, weight: .heavy))
                            .tracking(0.5)
                        Text("·")
                        Text(story.sourcesCount == 1 ? "1 medio" : "\(story.sourcesCount) medios")
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(.white.opacity(0.86))

                    Text(story.title)
                        .font(EditorialTheme.serifTitle(20, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .multilineTextAlignment(.leading)

                    HStack {
                        Text(story.oneLiner)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.80))
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        Text(story.relativeTimeText)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
            }
            .padding(16)
        }
        .frame(height: cardHeight)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(isSelected ? EditorialTheme.crimson : .clear, lineWidth: 2.5)
        )
        .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
    }
}
