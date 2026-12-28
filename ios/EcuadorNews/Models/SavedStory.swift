import Foundation
import SwiftData

@Model
final class SavedStoryRecord {
    @Attribute(.unique) var storyId: String
    var title: String
    var category: String
    var geoTag: String
    var leadSource: String
    var leadUrl: String
    var imageUrl: String?
    var oneLiner: String
    var savedAt: Date
    var encodedStoryJSON: Data

    init(story: Story, encodedData: Data) {
        self.storyId = story.storyId
        self.title = story.title
        self.category = story.category
        self.geoTag = story.geoTag
        self.leadSource = story.leadSource
        self.leadUrl = story.leadUrl
        self.imageUrl = story.imageUrl
        self.oneLiner = story.oneLiner
        self.savedAt = .now
        self.encodedStoryJSON = encodedData
    }

    func decodedStory() -> Story? {
        try? JSONDecoder().decode(Story.self, from: encodedStoryJSON)
    }
}
