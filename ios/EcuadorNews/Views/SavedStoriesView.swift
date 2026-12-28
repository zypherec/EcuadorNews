import SwiftData
import SwiftUI

struct SavedStoriesView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \SavedStoryRecord.savedAt, order: .reverse) private var savedRecords: [SavedStoryRecord]

    let isSplitMode: Bool
    let onSelectStory: (Story) -> Void

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if isSplitMode {
                    Text("Guardados")
                        .font(.system(size: 29, weight: .black))
                        .padding(.top, 4)
                }
                if savedRecords.isEmpty {
                    ContentUnavailableView(
                        "Sin historias guardadas",
                        systemImage: "bookmark",
                        description: Text("Toca el ícono de marcador en cualquier noticia para guardarla y leerla sin conexión.")
                    )
                    .padding(.top, 70)
                } else {
                    ForEach(savedRecords) { record in
                        if let story = record.decodedStory() {
                            Button {
                                onSelectStory(story)
                            } label: {
                                VisualStoryRowCard(
                                    story: story,
                                    isSelected: isSplitMode && store.selectedStory?.storyId == story.storyId,
                                    isSaved: true,
                                    onToggleSave: {
                                        store.toggleBookmark(story: story, in: modelContext, existingRecords: savedRecords)
                                    }
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(16)
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Guardados")
    }
}
