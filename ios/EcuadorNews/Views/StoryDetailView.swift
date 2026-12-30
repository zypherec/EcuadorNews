import SwiftUI

struct StoryDetailView: View {
    @Environment(NewsStore.self) private var store

    let story: Story
    var isUnfoldedSplit: Bool = false
    var isFocusReading: Bool = false
    var onToggleFocusReading: (() -> Void)? = nil
    var onCloseInSplit: (() -> Void)? = nil

    @State private var readerURL: URL?
    @State private var showReaderControls = false

    private var prefs: ReaderPreferences { ReaderPreferences.shared }
    private var theme: ReaderPaperTheme { prefs.paperTheme }
    private var fullNicheArticle: NicheArticleContent? {
        guard story.isNicheFeed else { return nil }
        return store.nicheArticle(for: story.storyId)
    }

    /// Bullets deduplicated against the subtitle (`oneLiner`) and headline (`title`),
    /// falling back to extra RSS extract sentences when available.
    private var distinctBullets: [String] {
        let normOneLiner = normalizedComparable(story.oneLiner)
        let normTitle = normalizedComparable(story.title)

        var filtered: [String] = []
        for bullet in story.bullets {
            let trimmed = bullet.trimmingCharacters(in: .whitespacesAndNewlines)
            let norm = normalizedComparable(trimmed)
            guard !norm.isEmpty else { continue }
            if norm == normOneLiner || norm == normTitle { continue }
            if !normOneLiner.isEmpty && (normOneLiner.hasPrefix(norm) || norm.hasPrefix(normOneLiner)) {
                // Only keep if bullet adds substantial new text (> 35 extra chars)
                if norm.count <= normOneLiner.count + 35 { continue }
            }
            if !filtered.contains(trimmed) {
                filtered.append(trimmed)
            }
        }

        if filtered.isEmpty,
           story.summarySource != "gemini",
           let rawExtract = story.coverage.first(where: { !$0.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })?.summary {
            let sentences = rawExtract
                .replacingOccurrences(of: "\n", with: " ")
                .components(separatedBy: ". ")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { $0.count >= 25 }
            for sentence in sentences.dropFirst() {
                let candidate = sentence.hasSuffix(".") || sentence.hasSuffix("?") || sentence.hasSuffix("!")
                    ? sentence
                    : "\(sentence)."
                let norm = normalizedComparable(candidate)
                if norm != normOneLiner && norm != normTitle && !normOneLiner.contains(norm) {
                    filtered.append(candidate)
                }
                if filtered.count >= 3 { break }
            }
        }

        return filtered
    }

    private func normalizedComparable(_ text: String) -> String {
        text.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters))
            .lowercased()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Masthead, Category & Always-Visible Editorial Action Pills
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        if story.isBreaking {
                            Text("ÚLTIMA HORA")
                                .font(.system(size: 9.5, weight: .heavy))
                                .tracking(0.4)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(EditorialTheme.crimson, in: Capsule())
                        }

                        HStack(spacing: 4) {
                            Text(story.category.uppercased())
                                .font(.caption2.weight(.heavy))
                                .foregroundStyle(EditorialTheme.crimson)
                                .lineLimit(1)

                            if !story.resolvedSubcategory.isEmpty {
                                Text("· \(story.resolvedSubcategory)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(theme.secondaryTextColor)
                                    .lineLimit(1)
                            } else if story.geoTag.caseInsensitiveCompare(story.category) != .orderedSame && !story.geoTag.isEmpty {
                                Text("· \(story.geoTag)")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(theme.secondaryTextColor)
                                    .lineLimit(1)
                            }
                        }
                        .layoutPriority(0)

                        Spacer(minLength: 4)

                        // Explicit action buttons (aA Typography/Theme + Focus Mode + Share + Close)
                        HStack(spacing: 5) {
                            Button {
                                showReaderControls.toggle()
                            } label: {
                                Image(systemName: "textformat.size")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundStyle(theme == .sepia || prefs.fontStep != 1 ? EditorialTheme.crimson : theme.primaryTextColor)
                                    .frame(width: 30, height: 30)
                                    .background(theme.subtleSurfaceColor, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .popover(isPresented: $showReaderControls, arrowEdge: .top) {
                                ReaderControlsPopover()
                                    .presentationCompactAdaptation(.popover)
                            }

                            if let onToggleFocusReading {
                                Button(action: onToggleFocusReading) {
                                    Image(systemName: isFocusReading ? "rectangle.split.2x1" : "arrow.up.left.and.arrow.down.right")
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(theme.primaryTextColor)
                                        .frame(width: 30, height: 30)
                                        .background(theme.subtleSurfaceColor, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }

                            if let url = story.resolvedLeadURL {
                                ShareLink(item: url, subject: Text(story.title)) {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(theme.primaryTextColor)
                                        .frame(width: 30, height: 30)
                                        .background(theme.subtleSurfaceColor, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }

                            if let onCloseInSplit {
                                Button(action: onCloseInSplit) {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 11.5, weight: .bold))
                                        .foregroundStyle(theme.secondaryTextColor)
                                        .frame(width: 30, height: 30)
                                        .background(theme.subtleSurfaceColor, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    }

                    Text(story.title)
                        .font(prefs.headlineFont(base: isUnfoldedSplit && !isFocusReading ? 23 : 26))
                        .foregroundStyle(theme.primaryTextColor)
                        .fixedSize(horizontal: false, vertical: true)

                    if !story.oneLiner.isEmpty && story.oneLiner != story.title {
                        Text(story.oneLiner)
                            .font(prefs.bodyFont(base: 15))
                            .foregroundStyle(theme.secondaryTextColor)
                            .lineSpacing(3)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            PublisherMasthead(sourceName: story.leadSource, fontSize: 12)
                            if let author = fullNicheArticle?.author, !author.isEmpty {
                                Text("·")
                                    .foregroundStyle(theme.secondaryTextColor.opacity(0.6))
                                Text(author)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(theme.secondaryTextColor)
                                    .lineLimit(1)
                            }
                        }

                        HStack(spacing: 6) {
                            Text(story.relativeTimeText)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(theme.secondaryTextColor)
                            if let mins = fullNicheArticle?.readingMinutes, mins > 0 {
                                Text("·")
                                    .foregroundStyle(theme.secondaryTextColor.opacity(0.6))
                                Text("\(mins) min de lectura")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(theme.secondaryTextColor)
                                    .lineLimit(1)
                            } else if !story.isNicheFeed {
                                Text("·")
                                    .foregroundStyle(theme.secondaryTextColor.opacity(0.6))
                                Text("Score \(Int(story.importanceScore))/100")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(theme.secondaryTextColor)
                            }
                        }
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

                // Body: Native Full Magazine Reader for Niche Feeds vs AI Brief & Multi-Source Coverage for Ecuador Press
                if story.isNicheFeed {
                    nicheMagazineBodySection
                } else {
                    ecuadorNewsBodySection
                }
            }
            .frame(maxWidth: isFocusReading ? 660 : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(theme.backgroundColor.ignoresSafeArea())
        .preferredColorScheme(theme.preferredColorScheme)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isUnfoldedSplit ? .hidden : .visible, for: .navigationBar)
        .sheet(item: $readerURL) { url in
            SafariReaderView(url: url)
                .ignoresSafeArea()
        }
    }

    // MARK: - Native Magazine Reader (Specialized Niche Articles)

    @ViewBuilder
    private var nicheMagazineBodySection: some View {
        if let article = fullNicheArticle, article.hasFullBody {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(article.blocks.enumerated()), id: \.offset) { _, block in
                    nicheBlockView(block)
                }
            }
            .padding(.top, 4)

            Divider()
                .overlay(theme.primaryTextColor.opacity(0.10))
                .padding(.top, 8)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Publicado en \(story.leadSource)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(theme.secondaryTextColor)
                    Text("\(article.readingMinutes) min de lectura")
                        .font(.caption2)
                        .foregroundStyle(theme.secondaryTextColor.opacity(0.75))
                }

                Spacer()

                if let leadURL = story.resolvedLeadURL {
                    Button {
                        readerURL = leadURL
                    } label: {
                        Label("Ver en web", systemImage: "arrow.up.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.primaryTextColor)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(theme.subtleSurfaceColor, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.bottom, 8)
        } else {
            // Fallback when a site is JS-protected / paywalled or still syncing full text
            let extraLines = distinctBullets
            if !extraLines.isEmpty {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(extraLines, id: \.self) { para in
                        Text(para)
                            .font(prefs.bodyFont(base: 16))
                            .foregroundStyle(theme.primaryTextColor)
                            .lineSpacing(6)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 4)
            }

            if let leadURL = story.resolvedLeadURL {
                Button {
                    readerURL = leadURL
                } label: {
                    Label("Leer artículo completo en \(story.leadSource)", systemImage: "doc.plaintext")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
        }
    }

    @ViewBuilder
    private func nicheBlockView(_ block: ArticleContentBlock) -> some View {
        switch block.type {
        case "heading":
            if let text = block.text, !text.isEmpty {
                Text(text)
                    .font(prefs.headlineFont(base: 19))
                    .foregroundStyle(theme.primaryTextColor)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }

        case "quote":
            if let text = block.text, !text.isEmpty {
                HStack(alignment: .top, spacing: 12) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(EditorialTheme.crimson)
                        .frame(width: 3.5)

                    Text(text)
                        .font(prefs.headlineFont(base: 15.5))
                        .italic()
                        .foregroundStyle(theme.primaryTextColor.opacity(0.92))
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(EditorialTheme.crimson.opacity(theme == .dark ? 0.14 : 0.06), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

        case "list_item":
            if let text = block.text, !text.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    Circle()
                        .fill(EditorialTheme.crimson)
                        .frame(width: 6, height: 6)
                        .padding(.top, 8)
                    Text(text)
                        .font(prefs.bodyFont(base: 15.5))
                        .foregroundStyle(theme.primaryTextColor)
                        .lineSpacing(5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 4)
            }

        case "image":
            if let imgURL = block.resolvedImageURL {
                VStack(alignment: .leading, spacing: 6) {
                    // Color.clear.overlay locks bounds so .scaledToFill() NEVER overflows the 7.6" half-pane width
                    Color.clear
                        .frame(height: isFocusReading ? 260 : 205)
                        .overlay {
                            AsyncImage(url: imgURL, transaction: Transaction(animation: .easeInOut(duration: 0.2))) { phase in
                                switch phase {
                                case .success(let image):
                                    image
                                        .resizable()
                                        .scaledToFill()
                                case .empty:
                                    theme.subtleSurfaceColor
                                        .overlay(ProgressView().tint(EditorialTheme.crimson))
                                default:
                                    Color.clear
                                }
                            }
                        }
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    if let caption = block.caption, !caption.isEmpty {
                        Text(caption)
                            .font(.caption)
                            .foregroundStyle(theme.secondaryTextColor)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.vertical, 4)
            }

        default:
            if let text = block.text, !text.isEmpty {
                Text(text)
                    .font(prefs.bodyFont(base: 16))
                    .foregroundStyle(theme.primaryTextColor)
                    .lineSpacing(6)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Ecuador General News Body (AI Summary + Perspectives + Multi-Source Coverage)

    @ViewBuilder
    private var ecuadorNewsBodySection: some View {
        // "En 15 segundos" Summary Box (only shown when bullets add genuinely new info beyond subtitle)
        let summaryBullets = distinctBullets
        if !summaryBullets.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(
                        story.summarySource == "gemini" ? "Resumen en 15 segundos" : "Más detalles",
                        systemImage: story.summarySource == "gemini" ? "sparkles" : "text.alignleft"
                    )
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(EditorialTheme.crimson)
                    Spacer()
                    if story.summarySource == "gemini" {
                        Text("IA")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(EditorialTheme.crimson)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    ForEach(summaryBullets, id: \.self) { bullet in
                        HStack(alignment: .top, spacing: 10) {
                            Circle()
                                .fill(EditorialTheme.crimson)
                                .frame(width: 6, height: 6)
                                .padding(.top, 7)
                            Text(bullet)
                                .font(prefs.bodyFont(base: 15))
                                .foregroundStyle(theme.primaryTextColor)
                                .lineSpacing(3)
                        }
                    }
                }
            }
            .padding(16)
            .background(
                LinearGradient(
                    colors: [
                        EditorialTheme.crimson.opacity(theme == .dark ? 0.14 : 0.08),
                        Color.indigo.opacity(theme == .dark ? 0.12 : 0.06),
                        Color.cyan.opacity(theme == .dark ? 0.08 : 0.05),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(EditorialTheme.crimson.opacity(0.20), lineWidth: 1)
            )
        }

        // "Cómo lo cubre cada medio" — shown only when real Gemini IA perspectives are available
        if let perspectives = story.perspectives,
           perspectives.generatedBy == "gemini",
           perspectives.angles.count >= 2 {
            perspectivesSection(perspectives)
        }

        // Multi-Source Coverage Comparator
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("COBERTURA (\(story.coverage.count))")
                    .font(.caption.weight(.heavy))
                    .tracking(0.6)
                    .foregroundStyle(theme.secondaryTextColor)
                Spacer()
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
                            .foregroundStyle(theme.secondaryTextColor)
                        }

                        Text(item.title)
                            .font(prefs.bodyFont(base: 14.5, weight: .bold))
                            .foregroundStyle(theme.primaryTextColor)
                            .multilineTextAlignment(.leading)

                        if !item.summary.isEmpty {
                            Text(item.summary)
                                .font(prefs.bodyFont(base: 12.5))
                                .foregroundStyle(theme.secondaryTextColor)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(theme.primaryTextColor.opacity(0.06), lineWidth: 1)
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

    @ViewBuilder
    private func perspectivesSection(_ perspectives: StoryPerspectives) -> some View {
        let columns: [GridItem] = (isUnfoldedSplit && isFocusReading)
            ? [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
            : [GridItem(.flexible())]

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Cómo lo cubre cada medio", systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(theme.primaryTextColor)
                Spacer()
                Text("Enfoques")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(EditorialTheme.crimson)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(EditorialTheme.crimsonSoft, in: Capsule())
            }

            if !perspectives.consensus.isEmpty {
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                        .padding(.top, 2)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("HECHO EN COMÚN")
                            .font(.system(size: 9.5, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(theme.secondaryTextColor)
                        Text(perspectives.consensus)
                            .font(prefs.bodyFont(base: 13))
                            .foregroundStyle(theme.primaryTextColor)
                            .lineSpacing(2)
                    }
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(theme == .dark ? 0.14 : 0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }

            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(perspectives.angles) { angle in
                    let matchedURL = urlForSource(named: angle.sourceName)
                    let accent = EditorialTheme.publisherColor(for: angle.sourceName)

                    Button {
                        if let matchedURL {
                            readerURL = matchedURL
                        }
                    } label: {
                        HStack(alignment: .top, spacing: 10) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(accent == .primary ? EditorialTheme.crimson : accent)
                                .frame(width: 3.5)

                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 6) {
                                    PublisherMasthead(sourceName: angle.sourceName, fontSize: 11.5)
                                    Spacer(minLength: 4)
                                    Text(angle.angleLabel.uppercased())
                                        .font(.system(size: 9, weight: .heavy))
                                        .tracking(0.4)
                                        .foregroundStyle(EditorialTheme.crimson)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(EditorialTheme.crimsonSoft, in: Capsule())
                                        .lineLimit(1)
                                }

                                Text(angle.focus)
                                    .font(prefs.bodyFont(base: 13))
                                    .foregroundStyle(theme.secondaryTextColor)
                                    .lineSpacing(2)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(theme.surfaceColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(theme.primaryTextColor.opacity(0.06), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(matchedURL == nil)
                }
            }
        }
        .padding(14)
        .background(theme.subtleSurfaceColor, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func urlForSource(named name: String) -> URL? {
        let lower = name.lowercased()
        if let exact = story.coverage.first(where: { $0.sourceName.lowercased() == lower })?.resolvedURL {
            return exact
        }
        if let partial = story.coverage.first(where: {
            $0.sourceName.lowercased().contains(lower) || lower.contains($0.sourceName.lowercased())
        })?.resolvedURL {
            return partial
        }
        return story.resolvedLeadURL
    }
}

// MARK: - Apple Books / Safari Reader style aA Popover

private struct ReaderControlsPopover: View {
    private var prefs: ReaderPreferences { ReaderPreferences.shared }

    var body: some View {
        @Bindable var bindablePrefs = prefs

        VStack(alignment: .leading, spacing: 14) {
            // Font Size Stepper
            VStack(alignment: .leading, spacing: 6) {
                Text("TAMAÑO DE TEXTO")
                    .font(.system(size: 10, weight: .heavy))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)

                HStack(spacing: 0) {
                    Button {
                        withAnimation(.snappy(duration: 0.15)) {
                            bindablePrefs.fontStep = max(0, bindablePrefs.fontStep - 1)
                        }
                    } label: {
                        Text("A")
                            .font(.system(size: 13, weight: .bold))
                            .frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.plain)
                    .disabled(prefs.fontStep <= 0)
                    .opacity(prefs.fontStep <= 0 ? 0.35 : 1)

                    Divider().frame(height: 20)

                    Text(prefs.fontStepLabel)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)

                    Divider().frame(height: 20)

                    Button {
                        withAnimation(.snappy(duration: 0.15)) {
                            bindablePrefs.fontStep = min(3, bindablePrefs.fontStep + 1)
                        }
                    } label: {
                        Text("A")
                            .font(.system(size: 19, weight: .bold))
                            .frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.plain)
                    .disabled(prefs.fontStep >= 3)
                    .opacity(prefs.fontStep >= 3 ? 0.35 : 1)
                }
                .background(EditorialTheme.pageBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            // Paper Theme Selector (Auto / Claro / Sepia / Oscuro)
            VStack(alignment: .leading, spacing: 6) {
                Text("FONDO DE LECTURA")
                    .font(.system(size: 10, weight: .heavy))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    ForEach(ReaderPaperTheme.allCases) { option in
                        let selected = prefs.paperTheme == option
                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                bindablePrefs.paperTheme = option
                            }
                        } label: {
                            VStack(spacing: 4) {
                                ZStack {
                                    Circle()
                                        .fill(option.swatchColor)
                                        .frame(width: 36, height: 36)
                                        .overlay(
                                            Circle()
                                                .stroke(selected ? EditorialTheme.crimson : Color.primary.opacity(0.18), lineWidth: selected ? 2.5 : 1)
                                        )
                                    if option == .automatic {
                                        Image(systemName: "circle.lefthalf.filled")
                                            .font(.system(size: 16))
                                            .foregroundStyle(.primary)
                                    } else if selected {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 12, weight: .bold))
                                            .foregroundStyle(option == .dark ? .white : EditorialTheme.crimson)
                                    }
                                }
                                Text(option.title)
                                    .font(.caption2.weight(selected ? .bold : .medium))
                                    .foregroundStyle(selected ? EditorialTheme.crimson : .secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            // Body Typography Toggle (Sans vs Editorial Serif)
            HStack(spacing: 8) {
                Button {
                    withAnimation(.snappy(duration: 0.15)) { bindablePrefs.useSerifBody = false }
                } label: {
                    Text("Sans")
                        .font(.system(size: 13, weight: .semibold, design: .default))
                        .foregroundStyle(!prefs.useSerifBody ? .white : .primary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(!prefs.useSerifBody ? EditorialTheme.crimson : EditorialTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    withAnimation(.snappy(duration: 0.15)) { bindablePrefs.useSerifBody = true }
                } label: {
                    Text("Serif Editorial")
                        .font(.system(size: 13, weight: .semibold, design: .serif))
                        .foregroundStyle(prefs.useSerifBody ? .white : .primary)
                        .frame(maxWidth: .infinity, minHeight: 34)
                        .background(prefs.useSerifBody ? EditorialTheme.crimson : EditorialTheme.pageBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(width: 268)
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
