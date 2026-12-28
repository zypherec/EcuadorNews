import SwiftData
import SwiftUI

struct StoryDetailView: View {
    let story: Story
    var isUnfoldedSplit: Bool = false
    var isFocusReading: Bool = false
    var onToggleFocusReading: (() -> Void)? = nil

    @Environment(NewsStore.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Query private var savedRecords: [SavedStoryRecord]

    @State private var readerURL: URL?

    private var isSaved: Bool {
        savedRecords.contains(where: { $0.storyId == story.storyId })
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Masthead, Category & Always-Visible Editorial Action Pills
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        if story.isBreaking {
                            Text("ÚLTIMA HORA")
                                .font(.system(size: 10, weight: .heavy))
                                .tracking(0.6)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(EditorialTheme.crimson, in: Capsule())
                        }

                        Text(story.category.uppercased())
                            .font(.caption.weight(.heavy))
                            .foregroundStyle(EditorialTheme.crimson)

                        if story.geoTag.caseInsensitiveCompare(story.category) != .orderedSame && !story.geoTag.isEmpty {
                            Text("· \(story.geoTag)")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 4)

                        // Explicit glass action buttons (always visible on 7.6" unfolded alongside iOS 27 vertical rail)
                        HStack(spacing: 6) {
                            if let onToggleFocusReading {
                                Button(action: onToggleFocusReading) {
                                    Image(systemName: isFocusReading ? "rectangle.split.2x1" : "arrow.up.left.and.arrow.down.right")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .frame(width: 32, height: 32)
                                        .background(EditorialTheme.pageBackground, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }

                            Button {
                                store.toggleBookmark(story: story, in: modelContext, existingRecords: savedRecords)
                            } label: {
                                Image(systemName: isSaved ? "bookmark.fill" : "bookmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(isSaved ? EditorialTheme.crimson : .primary)
                                    .frame(width: 32, height: 32)
                                    .background(EditorialTheme.pageBackground, in: Circle())
                            }
                            .buttonStyle(.plain)

                            if let url = story.resolvedLeadURL {
                                ShareLink(item: url, subject: Text(story.title)) {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .frame(width: 32, height: 32)
                                        .background(EditorialTheme.pageBackground, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Text(story.title)
                        .font(EditorialTheme.serifTitle(isUnfoldedSplit && !isFocusReading ? 23 : 26, weight: .bold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    if !story.oneLiner.isEmpty && story.oneLiner != story.title {
                        Text(story.oneLiner)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineSpacing(3)
                    }

                    HStack(spacing: 8) {
                        PublisherMasthead(sourceName: story.leadSource, fontSize: 12)
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Text(story.relativeTimeText)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                        Text("·")
                            .foregroundStyle(.tertiary)
                        Text("Score \(Int(story.importanceScore))/100")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 2)
                }

                // Magazine Hero Photo
                ZStack(alignment: .bottomLeading) {
                    StoryArtworkView(imageURL: story.resolvedImageURL, category: story.category)
                        .frame(height: isUnfoldedSplit && !isFocusReading ? 196 : 224)
                        .frame(maxWidth: .infinity)

                    if story.sourcesCount > 1 {
                        Label(
                            "Cobertura verificada · \(story.sourcesCount) medios de Ecuador",
                            systemImage: "checkmark.seal.fill"
                        )
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.ultraThinMaterial, in: Capsule())
                        .padding(12)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.10), radius: 12, y: 5)

                // "En 15 segundos" Summary Box
                if !story.bullets.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Label("Resumen en 15 segundos", systemImage: "sparkles")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(EditorialTheme.crimson)
                            Spacer()
                            Text(story.summarySource == "gemini" ? "Gemini IA" : "Automático")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(story.bullets, id: \.self) { bullet in
                                HStack(alignment: .top, spacing: 10) {
                                    Circle()
                                        .fill(EditorialTheme.crimson)
                                        .frame(width: 6, height: 6)
                                        .padding(.top, 6)
                                    Text(bullet)
                                        .font(.subheadline)
                                        .foregroundStyle(.primary)
                                        .lineSpacing(2)
                                }
                            }
                        }
                    }
                    .padding(16)
                    .background(
                        LinearGradient(
                            colors: [
                                EditorialTheme.crimson.opacity(0.08),
                                Color.indigo.opacity(0.07),
                                Color.cyan.opacity(0.06),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(EditorialTheme.crimson.opacity(0.18), lineWidth: 1)
                    )
                }

                // Multi-Source Coverage Comparator
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("COBERTURA COMPLETA (\(story.coverage.count))")
                            .font(.caption.weight(.heavy))
                            .tracking(0.6)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("Toca un medio para leer")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }

                    ForEach(story.coverage) { item in
                        Button {
                            readerURL = item.resolvedURL
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    PublisherMasthead(sourceName: item.sourceName)
                                    Spacer()
                                    HStack(spacing: 4) {
                                        Text(item.shortHourEC)
                                        Image(systemName: "arrow.up.right")
                                    }
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                }

                                Text(item.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)

                                if !item.summary.isEmpty {
                                    Text(item.summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                }
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Primary CTA -> Safari Reader Mode
                if let leadURL = story.resolvedLeadURL {
                    Button {
                        readerURL = leadURL
                    } label: {
                        Label("Leer artículo original en \(story.leadSource)", systemImage: "doc.plaintext")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 4)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color(uiColor: .systemBackground))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isUnfoldedSplit ? .hidden : .visible, for: .navigationBar)
        .sheet(item: $readerURL) { url in
            SafariReaderView(url: url)
                .ignoresSafeArea()
        }
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
