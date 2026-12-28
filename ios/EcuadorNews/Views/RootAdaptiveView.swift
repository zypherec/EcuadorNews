import SwiftUI

struct RootAdaptiveView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var todayPath = NavigationPath()
    @State private var briefingPath = NavigationPath()
    @State private var sourcesPath = NavigationPath()
    @State private var activeCompactStory: Story?
    @State private var showSettings = false
    @State private var isFocusReading = false

    private var isUnfolded: Bool {
        horizontalSizeClass == .regular
    }

    var body: some View {
        @Bindable var bindableStore = store

        TabView(selection: $bindableStore.selectedTab) {
            Tab(AppTab.today.rawValue, systemImage: AppTab.today.systemImage, value: AppTab.today) {
                adaptiveSplitContainer(path: $todayPath) {
                    TodayFeedView(
                        isSplitMode: isUnfolded,
                        onSelectStory: { handleSelectStory($0, in: .today) },
                        onOpenBriefing: { store.selectedTab = .briefing },
                        onOpenSettings: { showSettings = true }
                    )
                }
            }

            Tab(AppTab.briefing.rawValue, systemImage: AppTab.briefing.systemImage, value: AppTab.briefing) {
                adaptiveSplitContainer(path: $briefingPath) {
                    BriefingView(
                        isSplitMode: isUnfolded,
                        onSelectStory: { handleSelectStory($0, in: .briefing) },
                        onOpenSettings: { showSettings = true }
                    )
                }
            }

            Tab(AppTab.sources.rawValue, systemImage: AppTab.sources.systemImage, value: AppTab.sources) {
                adaptiveSplitContainer(path: $sourcesPath) {
                    SourcesView(
                        isSplitMode: isUnfolded,
                        onSelectSourceCompact: { source in
                            sourcesPath.append(source)
                        },
                        onSelectStory: { handleSelectStory($0, in: .sources) }
                    )
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tint(EditorialTheme.crimson)
        .sheet(isPresented: $showSettings) {
            SettingsSheetView()
        }
        .onAppear {
            BriefingNotificationManager.shared.onOpenBriefingRequested = {
                store.selectedTab = .briefing
            }
        }
        // Preserve exact reading position across iPhone Duo fold <-> unfold transitions
        .onChange(of: horizontalSizeClass) { _, newSizeClass in
            if newSizeClass == .regular {
                if let story = activeCompactStory {
                    store.selectedStoryID = story.storyId
                }
                todayPath = NavigationPath()
                briefingPath = NavigationPath()
                sourcesPath = NavigationPath()
                activeCompactStory = nil
            } else {
                isFocusReading = false
            }
        }
    }

    private func handleSelectStory(_ story: Story, in tab: AppTab) {
        store.selectedStoryID = story.storyId
        store.markAsRead(story.storyId)
        if !isUnfolded {
            activeCompactStory = story
            switch tab {
            case .today: todayPath.append(story)
            case .briefing: briefingPath.append(story)
            case .sources: sourcesPath.append(story)
            }
        }
    }

    @ViewBuilder
    private func adaptiveSplitContainer<PrimaryContent: View>(
        path: Binding<NavigationPath>,
        @ViewBuilder primary: @escaping () -> PrimaryContent
    ) -> some View {
        if isUnfolded {
            if isFocusReading {
                NavigationStack {
                    detailPane
                }
            } else if #available(iOS 27.1, *) {
                // Native iOS 27.1+ ArrangementView(.split) respects the iPhone Duo hinge crease automatically.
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
            // iPhone Duo Outer Display (5.4", compact): true NavigationStack with native Back button & swipe-back gesture
            NavigationStack(path: path) {
                primary()
                    .navigationDestination(for: NewsSourceStatus.self) { source in
                        SourceStoriesListView(
                            source: source,
                            isSplitMode: false,
                            onSelectStory: { story in
                                handleSelectStory(story, in: .sources)
                            }
                        )
                    }
                    .navigationDestination(for: Story.self) { story in
                        StoryDetailView(story: story)
                            .toolbar(.visible, for: .navigationBar)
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
