import Foundation
import SwiftData

@Model
final class NoteEntry {
    @Attribute(.unique) var id: UUID
    var sourceFilename: String
    var title: String
    var body: String
    var importedAt: Date
    var originalCreatedAt: Date?
    var updatedAt: Date

    @Relationship
    var category: CategoryNode?

    init(
        sourceFilename: String,
        title: String,
        body: String,
        originalCreatedAt: Date? = nil,
        category: CategoryNode? = nil
    ) {
        self.id = UUID()
        self.sourceFilename = sourceFilename
        self.title = title
        self.body = body
        self.importedAt = Date()
        self.originalCreatedAt = originalCreatedAt
        self.updatedAt = Date()
        self.category = category
    }
}
