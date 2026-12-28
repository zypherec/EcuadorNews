import SwiftData
import SwiftUI

struct TodayFeedView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Query private var savedRecords: [SavedStoryRecord]

    let isSplitMode: Bool
    let onSelectStory: (Story) -> Void
    let onOpenBriefing: () -> Void
    let onOpenSettings: () -> Void

    var body: some View {
        @Bindable var bindableStore = store
        let stories = store.filteredStories

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                // Apple News Today Header
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 0) {
                            Text("Ecuador")
                                .font(.system(size: 30, weight: .black))
                            Text("News")
                                .font(.system(size: 30, weight: .black))
                                .foregroundStyle(EditorialTheme.crimson)
                        }
                        Text("\(EditorialDateFormatter.todayHeaderEC()) · \(store.lastOrigin)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Button(action: onOpenSettings) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 36, height: 36)
                            .background(EditorialTheme.cardSurface, in: Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)

                // Category Pills
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(store.availableCategories, id: \.self) { category in
                            let isActive = store.selectedCategory == category
                            Button {
                                withAnimation(.snappy(duration: 0.2)) {
                                    store.selectedCategory = category
                                }
                            } label: {
                                Text(category)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(isActive ? .white : .secondary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 7)
                                    .background(
                                        isActive ? EditorialTheme.crimson : EditorialTheme.cardSurface,
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }

                // Briefing Diario Banner
                if let briefing = store.briefing, store.searchText.isEmpty {
                    Button(action: onOpenBriefing) {
                        HStack(spacing: 12) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                            VStack(alignment: .leading, spacing: 2) {
                                Text("Briefing · \(briefing.editionTitle)")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                Text("\(briefing.highlights.count) historias clave de Ecuador en 1 min")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(EditorialTheme.crimson)
                        }
                        .padding(13)
                        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }

                // Section Title
                HStack {
                    Text(store.selectedCategory == "Todas" ? "NOTICIAS PRINCIPALES" : store.selectedCategory.uppercased())
                        .font(.caption.weight(.heavy))
                        .tracking(0.8)
                        .foregroundStyle(EditorialTheme.crimson)
                    Spacer()
                    if !store.generatedAtLabel.isEmpty {
                        Text("Act. \(store.generatedAtLabel)")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.top, 2)

                if let hero = stories.first {
                    let heroSaved = savedRecords.contains(where: { $0.storyId == hero.storyId })
                    Button {
                        onSelectStory(hero)
                    } label: {
                        HeroStoryCard(
                            story: hero,
                            isSelected: isSplitMode && store.selectedStory?.storyId == hero.storyId,
                            isSaved: heroSaved,
                            onToggleSave: {
                                store.toggleBookmark(story: hero, in: modelContext, existingRecords: savedRecords)
                            }
                        )
                    }
                    .buttonStyle(.plain)

                    ForEach(Array(stories.dropFirst())) { story in
                        let isSaved = savedRecords.contains(where: { $0.storyId == story.storyId })
                        Button {
                            onSelectStory(story)
                        } label: {
                            VisualStoryRowCard(
                                story: story,
                                isSelected: isSplitMode && store.selectedStory?.storyId == story.storyId,
                                isSaved: isSaved,
                                onToggleSave: {
                                    store.toggleBookmark(story: story, in: modelContext, existingRecords: savedRecords)
                                }
                            )
                        }
                        .buttonStyle(.plain)
                    }
                } else {
                    ContentUnavailableView(
                        "Sin resultados",
                        systemImage: "newspaper",
                        description: Text("No hay noticias que coincidan con el filtro actual.")
                    )
                    .padding(.top, 36)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(EditorialTheme.pageBackground)
        .searchable(text: $bindableStore.searchText, prompt: "Buscar noticias, ciudades o medios")
        .refreshable {
            await store.refresh()
        }
    }
}
