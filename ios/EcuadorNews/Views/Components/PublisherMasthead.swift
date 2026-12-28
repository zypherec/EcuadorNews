import SwiftUI

struct PublisherMasthead: View {
    let sourceName: String
    var fontSize: CGFloat = 11

    var body: some View {
        Text(sourceName.uppercased())
            .font(
                EditorialTheme.usesSerifMasthead(for: sourceName)
                    ? .system(size: fontSize, weight: .black, design: .serif)
                    : .system(size: fontSize, weight: .heavy, design: .default)
            )
            .tracking(EditorialTheme.usesSerifMasthead(for: sourceName) ? 0.4 : 0.2)
            .foregroundStyle(EditorialTheme.publisherColor(for: sourceName))
            .lineLimit(1)
    }
}
