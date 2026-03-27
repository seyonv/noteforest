import Foundation
import Testing

@Test func createSingleCategory() async {
    let store = CategoryTreeStore()
    let id = await store.findOrCreatePath(["Books"])
    let snapshot = await store.snapshot()

    #expect(snapshot.count == 1)
    #expect(snapshot[0].name == "Books")
    #expect(snapshot[0].id == id)
}

@Test func createNestedPath() async {
    let store = CategoryTreeStore()
    _ = await store.findOrCreatePath(["Books", "Fiction", "Sci-Fi"])
    let snapshot = await store.snapshot()

    #expect(snapshot.count == 1)
    #expect(snapshot[0].name == "Books")
    #expect(snapshot[0].children.count == 1)
    #expect(snapshot[0].children[0].name == "Fiction")
    #expect(snapshot[0].children[0].children.count == 1)
    #expect(snapshot[0].children[0].children[0].name == "Sci-Fi")
}

@Test func reuseExistingPath() async {
    let store = CategoryTreeStore()
    let id1 = await store.findOrCreatePath(["Books", "Fiction"])
    let id2 = await store.findOrCreatePath(["Books", "Fiction"])

    // Same path should return same leaf node ID
    #expect(id1 == id2)

    let snapshot = await store.snapshot()
    #expect(snapshot.count == 1) // Still just one "Books" root
    #expect(snapshot[0].children.count == 1) // Still just one "Fiction"
}

@Test func caseInsensitiveMatching() async {
    let store = CategoryTreeStore()
    let id1 = await store.findOrCreatePath(["Books"])
    let id2 = await store.findOrCreatePath(["books"])

    #expect(id1 == id2)

    let snapshot = await store.snapshot()
    #expect(snapshot.count == 1)
}

@Test func noteCountIncrement() async {
    let store = CategoryTreeStore()
    let id = await store.findOrCreatePath(["Errands"])
    await store.incrementNoteCount(for: id)
    await store.incrementNoteCount(for: id)

    let snapshot = await store.snapshot()
    #expect(snapshot[0].noteCount == 2)
}

@Test func totalNotesTracking() async {
    let store = CategoryTreeStore()
    let id1 = await store.findOrCreatePath(["A"])
    let id2 = await store.findOrCreatePath(["B"])
    await store.incrementNoteCount(for: id1)
    await store.incrementNoteCount(for: id2)
    await store.incrementNoteCount(for: id2)

    let total = await store.totalNotes
    #expect(total == 3)
}

@Test func serializedTreeFormat() async {
    let store = CategoryTreeStore()
    let id1 = await store.findOrCreatePath(["Books", "Fiction"])
    await store.incrementNoteCount(for: id1)
    let id2 = await store.findOrCreatePath(["Errands"])
    await store.incrementNoteCount(for: id2)
    await store.incrementNoteCount(for: id2)

    let serialized = await store.serializedTree()
    #expect(serialized.contains("Books (0)"))
    #expect(serialized.contains("Fiction (1)"))
    #expect(serialized.contains("Errands (2)"))
}

@Test func emptyPathFallsBackToOther() async {
    let store = CategoryTreeStore()
    let id = await store.findOrCreatePath([])
    let snapshot = await store.snapshot()

    #expect(snapshot.count == 1)
    #expect(snapshot[0].name == "Other")
}

@Test func maxDepthClamped() async {
    let store = CategoryTreeStore()
    _ = await store.findOrCreatePath(["A", "B", "C", "D", "E", "F"]) // 6 levels, max is 4
    let snapshot = await store.snapshot()

    // Should clamp to maxDepth + 1 = 4 levels
    var depth = 0
    var nodes = snapshot
    while let first = nodes.first, !first.children.isEmpty {
        depth += 1
        nodes = first.children
    }
    #expect(depth <= CategoryNode.maxDepth)
}

@Test func multipleSiblingsAtSameLevel() async {
    let store = CategoryTreeStore()
    _ = await store.findOrCreatePath(["Books", "Fiction"])
    _ = await store.findOrCreatePath(["Books", "Non-Fiction"])
    _ = await store.findOrCreatePath(["Books", "Technical"])

    let snapshot = await store.snapshot()
    #expect(snapshot[0].children.count == 3)
}
