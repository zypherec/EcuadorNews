import SwiftUI

struct StoryArtworkView: View {
    let imageURL: URL?
    let category: String

    var body: some View {
        ZStack {
            EditorialTheme.categoryGradient(for: category)

            Image(systemName: symbolName(for: category))
                .font(.system(size: 32, weight: .semibold))
                .foregroundStyle(.white.opacity(0.22))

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
