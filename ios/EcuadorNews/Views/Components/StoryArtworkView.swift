import SwiftUI

struct StoryArtworkView: View {
    let imageURL: URL?
    let category: String

    var body: some View {
        // Color.clear.overlay strictly locks the frame to parent bounds so .scaledToFill() never overflows
        Color.clear
            .overlay {
                ZStack {
                    EditorialTheme.categoryGradient(for: category)

                    RadialGradient(
                        colors: [.white.opacity(0.20), .clear],
                        center: .topTrailing,
                        startRadius: 6,
                        endRadius: 180
                    )

                    // Subtle geometric accent positioned away from lower-left hero headline & metadata
                    VStack {
                        HStack {
                            Spacer()
                            Image(systemName: symbolName(for: category))
                                .font(.system(size: 40, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.14))
                                .padding(.top, 26)
                                .padding(.trailing, 22)
                        }
                        Spacer()
                    }

                    if let imageURL {
                        AsyncImage(url: imageURL, transaction: Transaction(animation: .easeInOut(duration: 0.25))) { phase in
                            switch phase {
                            case .success(let image):
                                image
                                    .resizable()
                                    .scaledToFill()
                            default:
                                Color.clear
                            }
                        }
                    }
                }
            }
            .clipped()
    }

    private func symbolName(for category: String) -> String {
        switch category {
        case "Seguridad": return "shield.lefthalf.filled"
        case "Política": return "building.columns.fill"
        case "Economía": return "chart.line.uptrend.xyaxis"
        case "Sociedad": return "cloud.rain.fill"
        case "Deportes": return "sportscourt.fill"
        case "Tecnología": return "cpu.fill"
        case "Internacional": return "globe.americas.fill"
        case "Entretenimiento": return "film.fill"
        default: return "newspaper.fill"
        }
    }
}
