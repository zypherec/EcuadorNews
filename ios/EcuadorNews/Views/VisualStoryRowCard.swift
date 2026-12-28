import SwiftUI

struct VisualStoryRowCard: View {
    let story: Story
    let isSelected: Bool
    let isSaved: Bool
    let onToggleSave: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    PublisherMasthead(sourceName: story.leadSource)

                    if story.isBreaking {
                        Circle()
                            .fill(EditorialTheme.crimson)
                            .frame(width: 6, height: 6)
                    }

                    Spacer(minLength: 0)
                }

                Text(story.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    Text(story.relativeTimeText)
                        .foregroundStyle(.secondary)

                    Text("·")
                        .foregroundStyle(.tertiary)

                    Label(
                        story.sourcesCount == 1 ? story.geoTag : "\(story.sourcesCount) medios",
                        systemImage: story.sourcesCount > 1 ? "square.stack.3d.up.fill" : "mappin.and.ellipse"
                    )
                    .foregroundStyle(story.sourcesCount > 1 ? EditorialTheme.crimson : .secondary)
                    .fontWeight(story.sourcesCount > 1 ? .semibold : .regular)
                }
                .font(.caption2)
            }

            ZStack(alignment: .bottomTrailing) {
                StoryArtworkView(imageURL: story.resolvedImageURL, category: story.category)
                    .frame(width: 88, height: 88)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button(action: onToggleSave) {
                    Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(isSaved ? EditorialTheme.crimson : .white)
                        .frame(width: 26, height: 26)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(5)
            }
        }
        .padding(13)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(
                    isSelected ? EditorialTheme.crimson : Color.primary.opacity(0.06),
                    lineWidth: isSelected ? 2 : 1
                )
        )
        .shadow(color: .black.opacity(0.04), radius: 8, y: 3)
    }
}
