import SwiftUI

struct RootAdaptiveView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var compactPath: [Story] = []
    @State private var showSettings = false
    @State private var isFocusReading = false

    private var isUnfolded: Bool {
        horizontalSizeClass == .regular
    }

    var body: some View {
        @Bindable var bindableStore = store

        TabView(selection: $bindableStore.selectedTab) {
            Tab(AppTab.today.rawValue, systemImage: AppTab.today.systemImage, value: AppTab.today) {
                adaptiveSplitContainer {
                    TodayFeedView(
                        isSplitMode: isUnfolded,
                        onSelectStory: handleSelectStory,
                        onOpenBriefing: { store.selectedTab = .briefing },
                        onOpenSettings: { showSettings = true }
                    )
                }
            }

            Tab(AppTab.briefing.rawValue, systemImage: AppTab.briefing.systemImage, value: AppTab.briefing) {
                adaptiveSplitContainer {
                    BriefingView(
                        isSplitMode: isUnfolded,
                        onSelectStory: handleSelectStory
                    )
                }
            }

            Tab(AppTab.sources.rawValue, systemImage: AppTab.sources.systemImage, value: AppTab.sources) {
                adaptiveSplitContainer {
                    SourcesView(
                        isSplitMode: isUnfolded,
                        onSelectStory: handleSelectStory
                    )
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(EditorialTheme.crimson)
        .sheet(isPresented: $showSettings) {
            SettingsSheetView()
        }
        // Preserve exact reading position across iPhone Duo fold <-> unfold transitions
        .onChange(of: horizontalSizeClass) { _, newSizeClass in
            if newSizeClass == .regular {
                // Keep the story that was open on the 5.4" outer screen visible in the 7.6" right pane
                if let top = compactPath.last {
                    store.selectedStoryID = top.storyId
                }
                compactPath.removeAll()
            } else {
                isFocusReading = false
            }
        }
    }

    private func handleSelectStory(_ story: Story) {
        store.selectedStoryID = story.storyId
        if !isUnfolded {
            compactPath = [story]
        }
    }

    @ViewBuilder
    private func adaptiveSplitContainer<PrimaryContent: View>(
        @ViewBuilder primary: @escaping () -> PrimaryContent
    ) -> some View {
        if isUnfolded {
            if isFocusReading {
                NavigationStack {
                    detailPane
                }
            } else if #available(iOS 27.1, *) {
                // Native iOS 27.1+ ArrangementView(.split) respects the iPhone Duo hinge crease automatically.
                // Avoid wrapping panes in NavigationStack when unfolded so UIKit's UINavigationController
                // does not inject the TabView's right-edge vertical rail safe area into the left column.
                ArrangementView {
                    primary()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .ignoresSafeArea(edges: .trailing)
                } secondary: {
                    detailPane
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .arrangementViewStyle(.split)
            } else {
                NavigationSplitView {
                    primary()
                } detail: {
                    detailPane
                }
            }
        } else {
            // iPhone Duo Outer Display (5.4", compact): single-column one-handed navigation
            NavigationStack(path: $compactPath) {
                primary()
                    .navigationDestination(for: Story.self) { story in
                        StoryDetailView(story: story)
                    }
            }
        }
    }

    @ViewBuilder
    private var detailPane: some View {
        if let story = store.selectedStory {
            StoryDetailView(
                story: story,
                isUnfoldedSplit: isUnfolded,
                isFocusReading: isFocusReading,
                onToggleFocusReading: isUnfolded ? {
                    withAnimation(.snappy(duration: 0.25)) {
                        isFocusReading.toggle()
                    }
                } : nil
            )
            .id(story.storyId)
        } else {
            ContentUnavailableView(
                "Selecciona una historia",
                systemImage: "newspaper",
                description: Text("Elige cualquier noticia de Ecuador para leer el resumen y comparar medios.")
            )
        }
    }
}
