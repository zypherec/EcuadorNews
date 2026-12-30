import SwiftUI

struct VisualStoryRowCard: View {
    let story: Story
    let isSelected: Bool
    var isRead: Bool = false
    var showSubcategory: Bool = false
    var readingMinutes: Int? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    PublisherMasthead(sourceName: story.leadSource)

                    if showSubcategory && !story.resolvedSubcategory.isEmpty {
                        Text(story.resolvedSubcategory)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Color.primary.opacity(0.06), in: Capsule())
                            .lineLimit(1)
                    }

                    if story.isBreaking {
                        Circle()
                            .fill(EditorialTheme.crimson)
                            .frame(width: 6, height: 6)
                    }

                    Spacer(minLength: 0)
                }

                Text(story.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isRead ? .secondary : .primary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    if isRead {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green.opacity(0.85))
                    }
                    Text(story.relativeTimeText)
                        .foregroundStyle(.secondary)

                    Text("·")
                        .foregroundStyle(.tertiary)

                    if let mins = readingMinutes, mins > 0 {
                        Label("\(mins) min", systemImage: "book.closed")
                            .foregroundStyle(.secondary)
                    } else {
                        Label(
                            story.sourcesCount == 1 ? story.geoTag : "\(story.sourcesCount) medios",
                            systemImage: story.sourcesCount > 1 ? "square.stack.3d.up.fill" : "mappin.and.ellipse"
                        )
                        .foregroundStyle(story.sourcesCount > 1 ? EditorialTheme.crimson : .secondary)
                        .fontWeight(story.sourcesCount > 1 ? .semibold : .regular)
                    }
                }
                .font(.caption2)
            }

            StoryArtworkView(imageURL: story.resolvedImageURL, category: story.category)
                .frame(width: 88, height: 88)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .opacity(isRead ? 0.72 : 1.0)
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
