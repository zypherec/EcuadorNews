import SwiftUI

struct MovieDetailView: View {
    let movie: MovieItem
    var isUnfoldedSplit: Bool = false
    var isFocusReading: Bool = false
    var onToggleFocusReading: (() -> Void)? = nil
    var onCloseInSplit: (() -> Void)? = nil

    @State private var safariURL: URL?

    private var reminderManager: MovieReminderManager { MovieReminderManager.shared }

    private static let supercinesURL = URL(string: "https://www.supercines.com/")!
    private static let multicinesURL = URL(string: "https://www.multicines.com.ec/")!

    var body: some View {
        let isReminded = reminderManager.isReminded(movie.movieId)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header status pill + actions
                HStack(spacing: 6) {
                    Text(statusBadgeLabel)
                        .font(.system(size: 9.5, weight: .heavy))
                        .tracking(0.4)
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(EditorialTheme.crimson, in: Capsule())

                    Text(metaLineText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    HStack(spacing: 5) {
                        if let onToggleFocusReading {
                            Button(action: onToggleFocusReading) {
                                Image(systemName: isFocusReading ? "rectangle.split.2x1" : "arrow.up.left.and.arrow.down.right")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .frame(width: 30, height: 30)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                            }
                            .buttonStyle(.plain)
                        }

                        if let shareURL = movie.trailerURL ?? URL(string: "https://www.themoviedb.org/movie/\(movie.movieId)") {
                            ShareLink(item: shareURL, subject: Text(movie.title)) {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(.primary)
                                    .frame(width: 30, height: 30)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                            }
                            .buttonStyle(.plain)
                        }

                        if let onCloseInSplit {
                            Button(action: onCloseInSplit) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 30, height: 30)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }

                // Cinematic 16:9 Backdrop Card
                ZStack(alignment: .bottomLeading) {
                    MovieArtworkView(url: movie.resolvedBackdropURL, title: movie.title)
                        .frame(height: isUnfoldedSplit && !isFocusReading ? 210 : 230)
                        .frame(maxWidth: .infinity)

                    LinearGradient(
                        stops: [
                            .init(color: .black.opacity(0.12), location: 0.0),
                            .init(color: .black.opacity(0.35), location: 0.45),
                            .init(color: .black.opacity(0.92), location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        if let tagline = movie.tagline, !tagline.isEmpty {
                            Text(tagline.uppercased())
                                .font(.system(size: 10, weight: .heavy))
                                .tracking(0.8)
                                .foregroundStyle(.white.opacity(0.78))
                                .lineLimit(1)
                        }

                        Text(movie.title)
                            .font(EditorialTheme.serifTitle(isUnfoldedSplit && !isFocusReading ? 24 : 27, weight: .bold))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 8) {
                            if movie.hasRating {
                                HStack(spacing: 3) {
                                    Image(systemName: "star.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.yellow)
                                    Text("\(movie.ratingText)/10")
                                        .font(.caption.weight(.heavy))
                                        .foregroundStyle(.white)
                                }
                                Text("·")
                                    .foregroundStyle(.white.opacity(0.5))
                            }
                            Text(movie.genres.joined(separator: " · "))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.88))
                                .lineLimit(1)
                        }
                    }
                    .padding(16)
                }
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .shadow(color: .black.opacity(0.12), radius: 12, y: 5)

                // Primary Actions (Trailer + Release Reminder for Próximamente)
                HStack(spacing: 10) {
                    if let trailer = movie.trailerURL {
                        Button {
                            safariURL = trailer
                        } label: {
                            Label("Ver tráiler oficial", systemImage: "play.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(EditorialTheme.crimson, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }

                    if movie.isUpcoming {
                        Button {
                            Task { await reminderManager.toggleReminder(for: movie) }
                        } label: {
                            Label(
                                isReminded ? "Aviso activado" : "Avísame al estreno",
                                systemImage: isReminded ? "bell.badge.fill" : "bell"
                            )
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isReminded ? .green : .primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(isReminded ? Color.green.opacity(0.14) : Color(uiColor: .secondarySystemGroupedBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(isReminded ? Color.green.opacity(0.35) : Color.primary.opacity(0.08), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }

                if let statusMsg = reminderManager.lastStatusMessage, movie.isUpcoming {
                    Text(statusMsg)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                }

                // Ecuador Cinemas Quick Access (Supercines & Multicines ONLY)
                if !movie.isUpcoming {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Horarios y boletos en Ecuador", systemImage: "ticket.fill")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text("Abre en Safari")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }

                        HStack(spacing: 10) {
                            cinemaButton(name: "Supercines", subtitle: "Guayaquil · Quito · Nacional", url: Self.supercinesURL)
                            cinemaButton(name: "Multicines", subtitle: "Quito · Cuenca · Ambato", url: Self.multicinesURL)
                        }
                    }
                    .padding(14)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }

                // Synopsis & Credits
                VStack(alignment: .leading, spacing: 8) {
                    Text("SINOPSIS")
                        .font(.caption.weight(.heavy))
                        .tracking(0.6)
                        .foregroundStyle(.secondary)

                    Text(movie.overview)
                        .font(.subheadline)
                        .foregroundStyle(.primary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)

                    if !movie.director.isEmpty {
                        HStack(spacing: 6) {
                            Text("Dirección:")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                            Text(movie.director)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(.top, 4)
                    }

                    if !movie.originalTitle.isEmpty && movie.originalTitle.caseInsensitiveCompare(movie.title) != .orderedSame {
                        HStack(spacing: 6) {
                            Text("Título original:")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                            Text(movie.originalTitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                // Cast Strip
                if !movie.cast.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("REPARTO PRINCIPAL")
                            .font(.caption.weight(.heavy))
                            .tracking(0.6)
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(movie.cast) { member in
                                    HStack(spacing: 9) {
                                        castAvatar(member)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(member.name)
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.primary)
                                                .lineLimit(1)
                                            if !member.character.isEmpty {
                                                Text(member.character)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                            }
                        }
                    }
                }

                // Attribution note required by TMDB free API terms
                HStack(spacing: 6) {
                    Image(systemName: "film.circle")
                        .font(.caption2)
                    Text("Datos de cartelera y estrenos en Ecuador provistos por TMDB.")
                        .font(.caption2)
                }
                .foregroundStyle(.tertiary)
                .padding(.top, 6)
            }
            .padding(.horizontal, isUnfoldedSplit ? 20 : 16)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Color(uiColor: .systemBackground))
        .sheet(item: $safariURL) { url in
            SafariReaderView(url: url)
                .ignoresSafeArea()
        }
    }

    private func cinemaButton(name: String, subtitle: String, url: URL) -> some View {
        Button {
            safariURL = url
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(name)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(EditorialTheme.crimson)
                }
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func castAvatar(_ member: MovieCastMember) -> some View {
        Group {
            if let url = member.resolvedProfileURL {
                Color.clear
                    .frame(width: 34, height: 34)
                    .overlay {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            default:
                                initialsCircle(member.initials)
                            }
                        }
                    }
                    .clipShape(Circle())
            } else {
                initialsCircle(member.initials)
            }
        }
    }

    private func initialsCircle(_ text: String) -> some View {
        Circle()
            .fill(EditorialTheme.crimsonSoft)
            .frame(width: 34, height: 34)
            .overlay {
                Text(text)
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(EditorialTheme.crimson)
            }
    }

    private var statusBadgeLabel: String {
        if movie.isUpcoming { return "PRÓXIMAMENTE" }
        return movie.isNewRelease ? "ESTRENO EN EC" : "EN CARTELERA EC"
    }

    private var metaLineText: String {
        var items = [movie.releaseDateShortEC]
        if let rt = movie.runtimeText { items.append(rt) }
        if !movie.certification.isEmpty { items.append(movie.certification) }
        return items.joined(separator: " · ")
    }
}
