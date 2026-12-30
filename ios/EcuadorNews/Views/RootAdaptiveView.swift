import SwiftUI

struct RootAdaptiveView: View {
    @Environment(NewsStore.self) private var store
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var todayPath = NavigationPath()
    @State private var sectionsPath = NavigationPath()
    @State private var briefingPath = NavigationPath()
    @State private var quitoPath = NavigationPath()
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
                        onSelectXPulseTopic: { handleSelectXPulseTopic($0) },
                        onOpenBriefing: { store.selectedTab = .briefing },
                        onOpenQuito: { store.selectedTab = .quito },
                        onOpenSettings: { showSettings = true }
                    )
                }
            }

            Tab(AppTab.sections.rawValue, systemImage: AppTab.sections.systemImage, value: AppTab.sections) {
                adaptiveSplitContainer(path: $sectionsPath) {
                    SectionsView(
                        isSplitMode: isUnfolded,
                        onSelectSectionCompact: { destination in
                            sectionsPath.append(destination)
                        },
                        onSelectStory: { handleSelectStory($0, in: .sections) },
                        onOpenDiscover: { topic in
                            store.openDiscover(forTopic: topic)
                        }
                    )
                }
            }

            Tab(AppTab.briefing.rawValue, systemImage: AppTab.briefing.systemImage, value: AppTab.briefing) {
                adaptiveSplitContainer(path: $briefingPath) {
                    BriefingView(
                        isSplitMode: isUnfolded,
                        onSelectStory: { handleSelectStory($0, in: .briefing) },
                        onOpenQuito: { store.selectedTab = .quito },
                        onOpenSettings: { showSettings = true }
                    )
                }
            }

            Tab(AppTab.quito.rawValue, systemImage: AppTab.quito.systemImage, value: AppTab.quito) {
                adaptiveSplitContainer(path: $quitoPath) {
                    QuitoView(
                        isSplitMode: isUnfolded,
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
        .onOpenURL { url in
            handleDeepLink(url)
        }
        // Reset right-pane selection cleanly whenever switching tabs in unfolded 7.6" mode
        .onChange(of: store.selectedTab) { _, _ in
            store.selectedStoryID = nil
            store.selectedXPulseTopicID = nil
            isFocusReading = false
        }
        // Preserve exact reading position across iPhone Duo fold <-> unfold transitions
        .onChange(of: horizontalSizeClass) { _, newSizeClass in
            if newSizeClass == .regular {
                if let story = activeCompactStory {
                    store.selectedStoryID = story.storyId
                }
                todayPath = NavigationPath()
                sectionsPath = NavigationPath()
                briefingPath = NavigationPath()
                quitoPath = NavigationPath()
                sourcesPath = NavigationPath()
                activeCompactStory = nil
            } else {
                isFocusReading = false
            }
        }
    }

    private func handleSelectStory(_ story: Story, in tab: AppTab) {
        store.selectedXPulseTopicID = nil
        store.selectedStoryID = story.storyId
        store.markAsRead(story.storyId)
        if !isUnfolded {
            activeCompactStory = story
            switch tab {
            case .today: todayPath.append(story)
            case .sections: sectionsPath.append(story)
            case .briefing: briefingPath.append(story)
            case .quito: break
            case .sources: sourcesPath.append(story)
            }
        }
    }

    private func handleSelectXPulseTopic(_ topic: XPulseTopic) {
        store.selectedStoryID = nil
        store.selectedXPulseTopicID = topic.id
        if !isUnfolded {
            todayPath.append(topic)
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme?.lowercased() == "ecuadornews" else { return }
        let host = url.host?.lowercased() ?? ""

        if host == "briefing" {
            store.selectedTab = .briefing
            return
        }

        if host == "sections" || host == "secciones" {
            store.selectedTab = .sections
            return
        }

        if host == "story" {
            let storyID = url.pathComponents.dropFirst().first ?? ""
            guard !storyID.isEmpty else { return }
            store.selectedTab = .today
            if let matched = store.story(withID: storyID) {
                handleSelectStory(matched, in: .today)
            } else {
                Task {
                    await store.refresh()
                    if let matched = store.story(withID: storyID) {
                        handleSelectStory(matched, in: .today)
                    }
                }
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
                detailPane
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                    .navigationDestination(for: SectionDestination.self) { destination in
                        SectionFeedView(
                            destination: destination,
                            isSplitMode: false,
                            onSelectStory: { story in
                                handleSelectStory(story, in: .sections)
                            },
                            onOpenDiscover: { topic in
                                store.openDiscover(forTopic: topic)
                            }
                        )
                    }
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
                    .navigationDestination(for: XPulseTopic.self) { topic in
                        XPulseDetailView(
                            topic: topic,
                            isUnfoldedSplit: false,
                            onOpenQuito: { store.selectedTab = .quito }
                        )
                    }
            }
        }
    }

    @ViewBuilder
    private var detailPane: some View {
        if store.selectedTab == .quito {
            QuitoTrafficMapView(isEmbeddedInSplit: true)
        } else if let topic = store.selectedXPulseTopic, store.selectedTab == .today {
            XPulseDetailView(
                topic: topic,
                isUnfoldedSplit: isUnfolded,
                onCloseInSplit: isUnfolded ? {
                    withAnimation(.snappy(duration: 0.2)) {
                        store.selectedXPulseTopicID = nil
                    }
                } : nil,
                onOpenQuito: { store.selectedTab = .quito }
            )
            .id(topic.id)
        } else if let story = store.selectedStory {
            StoryDetailView(
                story: story,
                isUnfoldedSplit: isUnfolded,
                isFocusReading: isFocusReading,
                onToggleFocusReading: isUnfolded ? {
                    withAnimation(.snappy(duration: 0.25)) {
                        isFocusReading.toggle()
                    }
                } : nil,
                onCloseInSplit: isUnfolded ? {
                    withAnimation(.snappy(duration: 0.2)) {
                        isFocusReading = false
                        store.selectedStoryID = nil
                    }
                } : nil
            )
            .id(story.storyId)
        } else if store.selectedTab == .briefing {
            BriefingSecondaryPaneView(
                onSelectStory: { handleSelectStory($0, in: .briefing) },
                onOpenQuito: { store.selectedTab = .quito }
            )
        } else {
            contextualEmptyDetailPane
        }
    }

    @ViewBuilder
    private var contextualEmptyDetailPane: some View {
        let content: (icon: String, badge: String, title: String, subtitle: String) = {
            switch store.selectedTab {
            case .today:
                return (
                    "newspaper",
                    "PORTADA",
                    "Selecciona una noticia",
                    "Elige una historia para leer el resumen y la cobertura."
                )
            case .sections:
                return (
                    "square.grid.2x2",
                    "SECCIONES",
                    "Explora por tema",
                    "Elige una sección y selecciona una noticia para leerla."
                )
            case .briefing:
                return (
                    "sparkles",
                    "BRIEFING",
                    "Resumen del día",
                    "Selecciona un tema para ver el detalle completo."
                )
            case .quito:
                return (
                    "location.fill",
                    "QUITO",
                    "Quito en vivo",
                    "Clima, Pico y Placa y tráfico en tiempo real."
                )
            case .sources:
                return (
                    "dot.radiowaves.left.and.right",
                    "FUENTES",
                    "Selecciona un medio",
                    "Elige un medio para ver sus noticias recientes."
                )
            }
        }()

        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(EditorialTheme.crimsonSoft)
                    .frame(width: 72, height: 72)
                Image(systemName: content.icon)
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(EditorialTheme.crimson)
            }

            VStack(spacing: 6) {
                Text(content.badge)
                    .font(.system(size: 10, weight: .heavy))
                    .tracking(1.0)
                    .foregroundStyle(EditorialTheme.crimson)

                Text(content.title)
                    .font(EditorialTheme.serifTitle(22, weight: .bold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                Text(content.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3)
                    .frame(maxWidth: 320)
            }

            if !store.stories.isEmpty {
                HStack(spacing: 8) {
                    Label("\(store.stories.count) historias", systemImage: "doc.text")
                    Text("·")
                    Label("\(store.sources.filter(\.enabled).count) medios", systemImage: "antenna.radiowaves.left.and.right")
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(EditorialTheme.pageBackground, in: Capsule())
                .padding(.top, 4)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemBackground))
    }
}
