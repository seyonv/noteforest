import Foundation
import SwiftData

// CATEGORY TREE STRUCTURE:
//
//   Root (nil parent)
//   ├── Errands (depth 0)
//   ├── Books (depth 0)
//   │   ├── Fiction (depth 1)
//   │   └── Non-Fiction (depth 1)
//   └── Hobbies (depth 0)
//       ├── Poker (depth 1)
//       │   ├── Tournament Play (depth 2)
//       │   └── Cash Games (depth 2)
//       └── Cooking (depth 1)
//
// Max depth: 3 (4 levels total: 0, 1, 2, 3)
// A note belongs to exactly one category (v1).

@Model
final class CategoryNode {
    @Attribute(.unique) var id: UUID
    var name: String
    var depth: Int
    var sortOrder: Int

    @Relationship(inverse: \CategoryNode.children)
    var parent: CategoryNode?

    @Relationship(deleteRule: .cascade)
    var children: [CategoryNode]

    @Relationship(deleteRule: .nullify)
    var notes: [NoteEntry]

    var noteCount: Int {
        notes.count
    }

    var totalNoteCount: Int {
        notes.count + children.reduce(0) { $0 + $1.totalNoteCount }
    }

    init(name: String, depth: Int = 0, parent: CategoryNode? = nil, sortOrder: Int = 0) {
        self.id = UUID()
        self.name = name
        self.depth = depth
        self.parent = parent
        self.sortOrder = sortOrder
        self.children = []
        self.notes = []
    }

    static let maxDepth = 3
}
