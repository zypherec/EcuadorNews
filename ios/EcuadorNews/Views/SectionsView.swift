import SwiftUI

struct SectionsView: View {
    @Environment(NewsStore.self) private var store

    var isSplitMode: Bool = false
    var onSelectSectionCompact: ((ThematicSection) -> Void)? = nil
    let onSelectStory: (Story) -> Void
    let onOpenDiscover: (String) -> Void

    @State private var selectedSectionInSplit: ThematicSection?

    private let gridColumns = [
        GridItem(.flexible(), spacing: 11),
        GridItem(.flexible(), spacing: 11),
    ]

    var body: some View {
        Group {
            if isSplitMode, let activeSection = selectedSectionInSplit {
                SectionFeedView(
                    section: activeSection,
                    isSplitMode: true,
                    onBackInSplit: {
                        withAnimation(.snappy(duration: 0.2)) {
                            selectedSectionInSplit = nil
                            store.selectedStoryID = nil
                        }
                    },
                    onSelectStory: onSelectStory,
                    onOpenDiscover: onOpenDiscover
                )
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        // Masthead
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 0) {
                                Text("Secciones")
                                    .font(.system(size: 29, weight: .black))
                                Text(" EC")
                                    .font(.system(size: 29, weight: .black))
                                    .foregroundStyle(EditorialTheme.crimson)
                            }
                            Text("Espacios temáticos con subsecciones automáticas")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 8)

                        // Visual Apple News Channels Grid
                        LazyVGrid(columns: gridColumns, spacing: 11) {
                            ForEach(CuratedFeedCatalog.sections) { section in
                                sectionChannelCard(section)
                            }
                        }

                        // Curated Discovery CTA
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
                                    Text("¿Más fútbol, tech o EVs?")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.primary)
                                    Text("Activa medios especializados en Fuentes → Descubrir sin saturar tu Portada.")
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
            }
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle("Secciones")
        .toolbar(.hidden, for: .navigationBar)
    }

    private func sectionChannelCard(_ section: ThematicSection) -> some View {
        let count = store.storyCount(forSection: section)

        return Button {
            if isSplitMode {
                withAnimation(.snappy(duration: 0.2)) {
                    store.selectedStoryID = nil
                    selectedSectionInSplit = section
                }
            } else {
                onSelectSectionCompact?(section)
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Image(systemName: section.sfSymbol)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    Spacer(minLength: 4)

                    Text("\(count)")
                        .font(.caption2.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.22), in: Capsule())
                }

                Spacer(minLength: 6)

                VStack(alignment: .leading, spacing: 3) {
                    Text(section.title)
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(.white)
                        .lineLimit(1)

                    Text(section.subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 126, alignment: .topLeading)
            .background(section.gradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 1)
            )
            .shadow(color: section.accentColor.opacity(0.22), radius: 8, y: 4)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Dedicated Thematic Section Feed with Automatic Subsections

struct SectionFeedView: View {
    @Environment(NewsStore.self) private var store

    let section: ThematicSection
    var isSplitMode: Bool = false
    var onBackInSplit: (() -> Void)? = nil
    let onSelectStory: (Story) -> Void
    let onOpenDiscover: (String) -> Void

    @State private var selectedSubsection: String = "Todo"

    var body: some View {
        let subsections = store.availableSubcategories(forSection: section)
        let items = store.stories(forSection: section, subcategory: selectedSubsection)

        VStack(spacing: 0) {
            if isSplitMode {
                HStack(spacing: 10) {
                    Button {
                        onBackInSplit?()
                    } label: {
                        Label("Secciones", systemImage: "chevron.left")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 13)
                            .padding(.vertical, 7)
                            .background(EditorialTheme.crimson, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Text("\(items.count) noticias")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(EditorialTheme.cardSurface, in: Capsule())
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 10)
                .background(EditorialTheme.pageBackground)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    // Section Hero Header
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("SECCIÓN DEDICADA")
                                .font(.system(size: 10, weight: .heavy))
                                .tracking(0.8)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.white.opacity(0.20), in: Capsule())

                            Spacer()

                            Image(systemName: section.sfSymbol)
                                .font(.system(size: 18, weight: .bold))
                                .foregroundStyle(.white.opacity(0.9))
                        }

                        Text(section.title)
                            .font(.system(size: 24, weight: .black))
                            .foregroundStyle(.white)

                        Text(section.subtitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.white.opacity(0.86))
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(section.gradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))

                    // Subsection Filter Strip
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

                    // Filtered Stories or Clean Discovery Empty State
                    if items.isEmpty {
                        VStack(spacing: 12) {
                            ContentUnavailableView(
                                selectedSubsection == "Todo"
                                    ? "Sin noticias en \(section.title)"
                                    : "Sin historias en \(selectedSubsection)",
                                systemImage: section.sfSymbol,
                                description: Text("Activa medios especializados en Fuentes → Descubrir para nutrir esta sección automáticamente.")
                            )
                            Button {
                                onOpenDiscover(section.discoverTopic)
                            } label: {
                                Label("Explorar fuentes en Descubrir", systemImage: "plus.circle.fill")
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
                                    showSubcategory: true
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, isSplitMode ? 6 : 12)
                .padding(.bottom, 28)
            }
            .id(section.id)
            .refreshable {
                await store.refresh()
            }
        }
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .background(EditorialTheme.pageBackground)
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isSplitMode ? .hidden : .visible, for: .navigationBar)
    }
}
