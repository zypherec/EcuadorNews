import SwiftUI

struct MoviesView: View {
    @Environment(NewsStore.self) private var store

    var isSplitMode: Bool
    var onSelectMovie: (MovieItem) -> Void
    var onOpenSettings: () -> Void

    @State private var showSearch = false

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        @Bindable var bindableStore = store
        let movies = store.filteredMovies

        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                headerRow

                if showSearch {
                    searchField(text: $bindableStore.movieSearchText)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                sectionSegmentedControl

                if store.moviesFeed != nil {
                    genreStrip
                }

                if store.moviesFeed == nil {
                    emptyUnconfiguredCard
                } else if movies.isEmpty {
                    emptyFilterCard
                } else {
                    if let featured = movies.first {
                        featuredMovieCard(featured)
                    }

                    let gridItems = movies.count > 1 ? Array(movies.dropFirst()) : movies
                    HStack {
                        Text(store.selectedCinemaSection.sectionHeading)
                            .font(.caption.weight(.heavy))
                            .tracking(0.6)
                            .foregroundStyle(EditorialTheme.crimson)
                        Spacer()
                        Text("\(movies.count) títulos")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 2)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(gridItems) { movie in
                            posterGridCard(movie)
                        }
                    }
                }
            }
            .padding(.horizontal, isSplitMode ? 14 : 16)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(EditorialTheme.pageBackground)
        .ignoresSafeArea(edges: isSplitMode ? .trailing : [])
        .refreshable {
            await store.refresh()
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 0) {
                    Text("Cine")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(.primary)
                    Text("EC")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(EditorialTheme.crimson)
                }
                Text("Cartelera oficial · Ecuador")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                withAnimation(.snappy(duration: 0.22)) {
                    showSearch.toggle()
                    if !showSearch {
                        store.movieSearchText = ""
                    }
                }
            } label: {
                Image(systemName: showSearch ? "xmark" : "magnifyingglass")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(showSearch ? EditorialTheme.crimson : .primary)
                    .frame(width: 36, height: 36)
                    .background(EditorialTheme.cardSurface, in: Circle())
                    .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
            }
            .buttonStyle(.plain)

            Button(action: onOpenSettings) {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .background(EditorialTheme.cardSurface, in: Circle())
                    .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
            }
            .buttonStyle(.plain)
        }
    }

    private func searchField(text: Binding<String>) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("Buscar película, género o director...", text: text)
                .font(.subheadline)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !text.wrappedValue.isEmpty {
                Button {
                    text.wrappedValue = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - 3-Way Section Switcher (En Cartelera | Estrenos | Próximamente)

    private var sectionSegmentedControl: some View {
        HStack(spacing: 4) {
            ForEach(CinemaSection.allCases) { section in
                let isSelected = store.selectedCinemaSection == section
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        store.selectedCinemaSection = section
                        store.selectedMovieGenre = "Todas"
                        store.selectedMovieID = nil
                    }
                } label: {
                    Text(isSplitMode ? section.rawValue : section.compactLabel)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? EditorialTheme.cardSurface : .clear)
                                .shadow(color: isSelected ? .black.opacity(0.06) : .clear, radius: 4, y: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
    }

    // MARK: - Genre Filter Pills

    private var genreStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 7) {
                ForEach(store.availableMovieGenres, id: \.self) { genre in
                    let selected = store.selectedMovieGenre == genre
                    Button {
                        withAnimation(.snappy(duration: 0.18)) {
                            store.selectedMovieGenre = genre
                        }
                    } label: {
                        Text(genre)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(selected ? .white : .secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(
                                Capsule().fill(selected ? EditorialTheme.crimson : EditorialTheme.cardSurface)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.trailing, 16)
        }
        .mask(
            HStack(spacing: 0) {
                Rectangle()
                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 24)
            }
        )
    }

    // MARK: - Featured Banner Card

    private func featuredMovieCard(_ movie: MovieItem) -> some View {
        let isSelected = isSplitMode && store.selectedMovieID == movie.movieId

        return Button {
            onSelectMovie(movie)
        } label: {
            ZStack(alignment: .bottomLeading) {
                MovieArtworkView(url: movie.resolvedBackdropURL, title: movie.title)
                    .frame(height: 178)
                    .frame(maxWidth: .infinity)

                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.18), location: 0.0),
                        .init(color: .black.opacity(0.42), location: 0.48),
                        .init(color: .black.opacity(0.92), location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(featuredBadgeText(for: movie))
                            .font(.system(size: 10, weight: .heavy))
                            .tracking(0.5)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(EditorialTheme.crimson, in: Capsule())

                        Spacer()

                        if movie.hasRating {
                            HStack(spacing: 3) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.yellow)
                                Text(movie.ratingText)
                                    .font(.caption2.weight(.heavy))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(.black.opacity(0.55), in: Capsule())
                        } else {
                            Text(movie.releaseDateShortEC)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(.black.opacity(0.55), in: Capsule())
                        }
                    }

                    Spacer()

                    Text(featuredSubtitle(for: movie))
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.4)
                        .foregroundStyle(.white.opacity(0.82))
                        .lineLimit(1)

                    Text(movie.title)
                        .font(EditorialTheme.serifTitle(20, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .padding(14)
            }
            .frame(height: 178)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isSelected ? EditorialTheme.crimson : .clear, lineWidth: 2.5)
            )
            .shadow(color: .black.opacity(0.10), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2-Column Poster Card

    private func posterGridCard(_ movie: MovieItem) -> some View {
        let isSelected = isSplitMode && store.selectedMovieID == movie.movieId

        return Button {
            onSelectMovie(movie)
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .bottomLeading) {
                    MovieArtworkView(url: movie.resolvedPosterURL, title: movie.title)
                        .frame(height: isSplitMode ? 185 : 195)
                        .frame(maxWidth: .infinity)

                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.28), location: 0.0),
                            .init(color: .clear, location: 0.35),
                            .init(color: .black.opacity(0.82), location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    VStack(alignment: .leading) {
                        HStack {
                            Text(movie.certification)
                                .font(.system(size: 9.5, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(.black.opacity(0.60), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                            Spacer()

                            if movie.hasRating {
                                HStack(spacing: 2) {
                                    Image(systemName: "star.fill")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.yellow)
                                    Text(movie.ratingText)
                                        .font(.system(size: 10, weight: .heavy))
                                        .foregroundStyle(.white)
                                }
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(.black.opacity(0.60), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                        }

                        Spacer()

                        Text(movie.badgeText.uppercased())
                            .font(.system(size: 9.5, weight: .heavy))
                            .tracking(0.4)
                            .foregroundStyle(.white.opacity(0.90))
                            .lineLimit(1)
                    }
                    .padding(9)
                }
                .frame(height: isSplitMode ? 185 : 195)

                VStack(alignment: .leading, spacing: 3) {
                    Text(movie.title)
                        .font(EditorialTheme.serifTitle(13.5, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .frame(minHeight: 34, alignment: .topLeading)

                    Text("\(movie.genres.first ?? "Cine") · \(movie.releaseDateCompactEC)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .padding(10)
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .background(EditorialTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? EditorialTheme.crimson : Color.primary.opacity(0.06), lineWidth: isSelected ? 2.5 : 1)
            )
            .shadow(color: .black.opacity(0.05), radius: 8, y: 3)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Empty States

    private var emptyUnconfiguredCard: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(EditorialTheme.crimsonSoft)
                    .frame(width: 58, height: 58)
                Image(systemName: "film.stack")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(EditorialTheme.crimson)
            }

            Text("Cartelera de Ecuador lista para activar")
                .font(EditorialTheme.serifTitle(18, weight: .bold))
                .multilineTextAlignment(.center)

            Text("Cuando agregues tu secreto TMDB_API_KEY en GitHub Actions y corra el workflow, aquí aparecerán automáticamente las películas en cartelera, estrenos y próximos lanzamientos en Ecuador.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)

            Button {
                Task { await store.refresh() }
            } label: {
                Label("Comprobar cartelera ahora", systemImage: "arrow.clockwise")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(EditorialTheme.crimson, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.top, 12)
    }

    private var emptyFilterCard: some View {
        VStack(spacing: 10) {
            Image(systemName: "film")
                .font(.title2)
                .foregroundStyle(.secondary)
            Text("No hay películas con ese filtro")
                .font(.subheadline.weight(.semibold))
            Button("Mostrar todas") {
                store.selectedMovieGenre = "Todas"
                store.movieSearchText = ""
            }
            .font(.caption.weight(.bold))
            .foregroundStyle(EditorialTheme.crimson)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    // MARK: - Helpers

    private func featuredBadgeText(for movie: MovieItem) -> String {
        switch store.selectedCinemaSection {
        case .nowPlaying: return movie.isNewRelease ? "ESTRENO EN ECUADOR" : "DESTACADA EN ECUADOR"
        case .upcoming: return "PRÓXIMAMENTE"
        }
    }

    private func featuredSubtitle(for movie: MovieItem) -> String {
        var parts = Array(movie.genres.prefix(2))
        if let rt = movie.runtimeText {
            parts.append(rt)
        }
        return parts.joined(separator: " · ").uppercased()
    }
}

/// Safe full-bleed artwork loader that never expands parent layout widths past the iPhone Duo hinge.
struct MovieArtworkView: View {
    let url: URL?
    let title: String

    var body: some View {
        Color.clear
            .overlay {
                if let url {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        default:
                            placeholderGradient
                        }
                    }
                } else {
                    placeholderGradient
                }
            }
            .clipped()
    }

    private var placeholderGradient: some View {
        let hash = abs(title.hashValue)
        let palettes: [[Color]] = [
            [Color(red: 0.78, green: 0.14, blue: 0.28), Color(red: 0.14, green: 0.08, blue: 0.16)],
            [Color(red: 0.11, green: 0.32, blue: 0.62), Color(red: 0.07, green: 0.11, blue: 0.22)],
            [Color(red: 0.76, green: 0.38, blue: 0.08), Color(red: 0.18, green: 0.10, blue: 0.08)],
            [Color(red: 0.10, green: 0.44, blue: 0.34), Color(red: 0.06, green: 0.14, blue: 0.14)],
        ]
        let colors = palettes[hash % palettes.count]
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
            .overlay {
                Image(systemName: "film")
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(.white.opacity(0.28))
            }
    }
}
