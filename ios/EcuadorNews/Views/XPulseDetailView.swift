import SwiftUI

struct XPulseDetailView: View {
    @Environment(NewsStore.self) private var store

    let topic: XPulseTopic
    var isUnfoldedSplit: Bool = false
    var onCloseInSplit: (() -> Void)? = nil
    var onOpenQuito: (() -> Void)? = nil

    @State private var safariURL: URL?

    var body: some View {
        let posts = store.xPosts(for: topic)
        let handles = store.xHandles(for: topic)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Header row (Badge + Category · City + Close in 7.6")
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        urgencyPill

                        Text("\(topic.displayCategory.uppercased()) · \(topic.displayCity)")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        Spacer(minLength: 4)

                        if let onCloseInSplit {
                            Button(action: onCloseInSplit) {
                                Image(systemName: "xmark")
                                    .font(.system(size: 11.5, weight: .bold))
                                    .foregroundStyle(.secondary)
                                    .frame(width: 30, height: 30)
                                    .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    Text(topic.title)
                        .font(EditorialTheme.serifTitle(isUnfoldedSplit ? 23 : 26, weight: .bold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(topic.summary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3.5)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 6) {
                        if !handles.isEmpty {
                            Text(handles.joined(separator: " · "))
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text("·")
                                .foregroundStyle(.tertiary)
                        }
                        Text(topic.relativeTimeText)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 2)
                }

                // Community Pulse / What people report on X
                if let pulse = topic.communityPulse, !pulse.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Label("QUÉ SE REPORTA EN 𝕏", systemImage: "bubble.left.and.bubble.right.fill")
                            .font(.system(size: 10.5, weight: .heavy))
                            .tracking(0.6)
                            .foregroundStyle(EditorialTheme.crimson)

                        Text(pulse)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(EditorialTheme.crimsonSoft, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(EditorialTheme.crimson.opacity(0.20), lineWidth: 1)
                    )
                }

                // Quick Quito Map bridge if this topic relates to Quito mobility
                if topic.displayCity.caseInsensitiveCompare("Quito") == .orderedSame
                    && (topic.displayCategory.caseInsensitiveCompare("Movilidad") == .orderedSame || posts.contains(where: { $0.kind == "quito_traffic" })),
                   let onOpenQuito {
                    Button(action: onOpenQuito) {
                        HStack(spacing: 12) {
                            Image(systemName: "map.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.blue, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ver en el mapa de Quito")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.primary)
                                Text("Tráfico en vivo y alertas en tus rutas")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.blue)
                        }
                        .padding(13)
                        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }

                // Supporting Verified Posts from X
                if !posts.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("PUBLICACIONES VERIFICADAS (\(posts.count))")
                            .font(.caption.weight(.heavy))
                            .tracking(0.6)
                            .foregroundStyle(.secondary)

                        ForEach(posts) { post in
                            verifiedPostCard(post)
                        }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .navigationTitle("Pulso 𝕏")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isUnfoldedSplit ? .hidden : .visible, for: .navigationBar)
        .sheet(item: $safariURL) { url in
            SafariReaderView(url: url)
                .ignoresSafeArea()
        }
    }

    @ViewBuilder
    private var urgencyPill: some View {
        if topic.isUrgent {
            Text("EN VIVO")
                .font(.system(size: 9.5, weight: .heavy))
                .tracking(0.5)
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(EditorialTheme.crimson, in: Capsule())
        } else if topic.isHigh {
            Text("DESTACADO")
                .font(.system(size: 9.5, weight: .heavy))
                .tracking(0.5)
                .foregroundStyle(.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.15), in: Capsule())
        }
    }

    private func verifiedPostCard(_ post: XFeedPost) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Text(post.initials)
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(post.avatarColor, in: Circle())

                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 4) {
                        Text(post.authorName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        if post.verifiedOfficial {
                            Image(systemName: "checkmark.seal.fill")
                                .font(.caption2)
                                .foregroundStyle(.blue)
                        }
                    }
                    Text("\(post.authorHandle) · \(post.relativeTimeText)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if let url = post.resolvedURL {
                    Button {
                        safariURL = url
                    } label: {
                        Label("Ver en 𝕏", systemImage: "arrow.up.right")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(post.cleanedText)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if let imgURL = post.resolvedImageURL {
                Color.clear
                    .frame(height: 190)
                    .overlay {
                        AsyncImage(url: imgURL, transaction: Transaction(animation: .easeInOut(duration: 0.2))) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            case .empty:
                                Color(uiColor: .tertiarySystemFill)
                                    .overlay(ProgressView().tint(EditorialTheme.crimson))
                            default:
                                Color.clear
                            }
                        }
                    }
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EditorialTheme.cardSurface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }
}
