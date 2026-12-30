import SwiftUI

struct SectionsView: View {
    @Environment(NewsStore.self) private var store

    var isSplitMode: Bool = false
    var onSelectSectionCompact: ((SectionDestination) -> Void)? = nil
    let onSelectStory: (Story) -> Void
    let onOpenDiscover: (String) -> Void

    @State private var splitNavPath = NavigationPath()

    private let gridColumns = [
        GridItem(.flexible(), spacing: 11),
        GridItem(.flexible(), spacing: 11),
    ]

    var body: some View {
        Group {
            if isSplitMode {
                // Native NavigationStack inside the 7.6" left pane for native iOS Back button & swipe-back gesture
                NavigationStack(path: $splitNavPath) {
                    sectionsRootScroll
                        .navigationDestination(for: SectionDestination.self) { dest in
                            SectionFeedView(
                                destination: dest,
                                isSplitMode: true,
                                onSelectStory: onSelectStory,
                                onOpenDiscover: onOpenDiscover
                            )
                        }
                }
                .onChange(of: splitNavPath.count) { _, newCount in
                    if newCount == 0 {
                        store.selectedStoryID = nil
                    }
                }
            } else {
                sectionsRootScroll
            }
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
    }

    private var sectionsRootScroll: some View {
        let nicheList = store.activeNicheSections

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                // Masthead
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 0) {
                        Text("Secciones")
                            .font(.system(size: 29, weight: .black))
                        Text(" EC")
                            .font(.system(size: 29, weight: .black))
                            .foregroundStyle(EditorialTheme.crimson)
                    }
                    Text("Explora por tema")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)

                // BLOCK 1: TEMAS ESPECIALIZADOS (Clean iOS Grouped Card — zero rainbow clutter)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("TEMAS ESPECIALIZADOS")
                            .font(.caption.weight(.heavy))
                            .tracking(0.8)
                            .foregroundStyle(EditorialTheme.crimson)
                        Spacer()
                        Text("Lectura completa")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }

                    if nicheList.isEmpty {
                        Button {
                            onOpenDiscover("Todos")
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "book.pages.fill")
                                    .font(.system(size: 16, weight: .bold))
                                    .foregroundStyle(EditorialTheme.crimson)
                                    .frame(width: 38, height: 38)
                                    .background(EditorialTheme.crimsonSoft, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Agrega medios especializados")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.primary)
                                    Text("Deportes, tecnología, motor y negocios en modo lectura.")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                }

                                Spacer(minLength: 4)

                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(14)
                            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(nicheList.enumerated()), id: \.element.id) { idx, section in
                                nicheChannelRow(section)
                                if idx < nicheList.count - 1 {
                                    Divider()
                                        .padding(.leading, 62)
                                }
                            }
                        }
                        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                        )
                    }
                }

                // BLOCK 2: ACTUALIDAD ECUADOR (Refined 2-Column Editorial Surface Grid)
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("ACTUALIDAD ECUADOR")
                            .font(.caption.weight(.heavy))
                            .tracking(0.8)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("Prensa nacional")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }

                    LazyVGrid(columns: gridColumns, spacing: 10) {
                        ForEach(CuratedFeedCatalog.ecuadorSections) { section in
                            ecuadorChannelCard(section)
                        }
                    }
                }

                // Discover CTA
                Button {
                    onOpenDiscover("Todos")
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 11, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Descubrir más medios")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.primary)
                            Text("Deportes, tecnología, motor, negocios y más.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.leading)
                        }

                        Spacer(minLength: 4)

                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(EditorialTheme.crimson)
                    }
                    .padding(14)
                    .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.primary.opacity(0.06), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .refreshable {
            await store.refresh()
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Secciones")
        .toolbar(.hidden, for: .navigationBar)
    }

    private func navigate(to destination: SectionDestination) {
        if isSplitMode {
            store.selectedStoryID = nil
            splitNavPath.append(destination)
        } else {
            onSelectSectionCompact?(destination)
        }
    }

    private func nicheChannelRow(_ section: ThematicSection) -> some View {
        let count = store.storyCount(forSection: section, scope: .niche)
        let sourcesLabel = store.nicheSourceNames(forSection: section)

        return Button {
            navigate(to: SectionDestination(section: section, scope: .niche))
        } label: {
            HStack(spacing: 12) {
                Image(systemName: section.sfSymbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(section.accentColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if !sourcesLabel.isEmpty {
                        Text(sourcesLabel)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                Text("\(count)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.06), in: Capsule())

                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func ecuadorChannelCard(_ section: ThematicSection) -> some View {
        let count = store.storyCount(forSection: section, scope: .ecuador)

        return Button {
            navigate(to: SectionDestination(section: section, scope: .ecuador))
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    Image(systemName: section.sfSymbol)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(section.accentColor)
                        .frame(width: 32, height: 32)
                        .background(section.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

                    Spacer(minLength: 4)

                    Text("\(count)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(section.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(section.subtitle)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.primary.opacity(0.06), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Dedicated Thematic Section Feed (Native iOS Navigation Bar Back Button in Both 5.4" & 7.6")

struct SectionFeedView: View {
    @Environment(NewsStore.self) private var store

    let destination: SectionDestination
    var isSplitMode: Bool = false
    let onSelectStory: (Story) -> Void
    let onOpenDiscover: (String) -> Void

    @State private var selectedSubsection: String = "Todo"

    private var section: ThematicSection { destination.section }
    private var scope: SectionScope { destination.scope }

    var body: some View {
        let subsections = store.availableSubcategories(forSection: section, scope: scope)
        let items = store.stories(forSection: section, scope: scope, subcategory: selectedSubsection)
        let headerSubtitle = scope == .niche ? store.nicheSourceNames(forSection: section) : section.subtitle

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                // Section Hero Header
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(section.title)
                            .font(.system(size: 24, weight: .black))
                            .foregroundStyle(.white)

                        Text(headerSubtitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.88))
                            .lineLimit(2)
                    }

                    Spacer(minLength: 8)

                    Image(systemName: section.sfSymbol)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                        .frame(width: 44, height: 44)
                        .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(section.gradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                // Subsection Filter Strip (only shown when >1 subsection available)
                if subsections.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(subsections, id: \.self) { sub in
                                let isActive = selectedSubsection == sub
                                Button {
                                    withAnimation(.snappy(duration: 0.2)) {
                                        selectedSubsection = sub
                                    }
                                } label: {
                                    Text(sub)
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(isActive ? .white : .secondary)
                                        .padding(.horizontal, 13)
                                        .padding(.vertical, 7)
                                        .background(
                                            isActive ? section.accentColor : EditorialTheme.cardSurface,
                                            in: Capsule()
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                    .contentMargins(.horizontal, 16, for: .scrollContent)
                    .padding(.horizontal, -16)
                }

                // Stories List or Empty State
                if items.isEmpty {
                    VStack(spacing: 12) {
                        ContentUnavailableView(
                            selectedSubsection == "Todo"
                                ? "Sin artículos en \(section.title)"
                                : "Sin artículos en \(selectedSubsection)",
                            systemImage: section.sfSymbol,
                            description: Text("Agrega más medios de \(section.title) en Descubrir.")
                        )
                        Button {
                            onOpenDiscover(section.discoverTopic)
                        } label: {
                            Label("Descubrir fuentes", systemImage: "plus.circle.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(EditorialTheme.crimson, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.top, 24)
                } else {
                    ForEach(items) { story in
                        Button {
                            onSelectStory(story)
                        } label: {
                            VisualStoryRowCard(
                                story: story,
                                isSelected: isSplitMode && store.selectedStory?.storyId == story.storyId,
                                isRead: store.isRead(story.storyId),
                                showSubcategory: true,
                                readingMinutes: store.readingMinutes(for: story)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .id("\(section.id)_\(scope.rawValue)")
        .refreshable {
            await store.refresh()
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
