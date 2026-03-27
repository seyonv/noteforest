import Foundation
import Testing

@Test @MainActor func initialStateIsEmpty() {
    let vm = TreeViewModel()
    #expect(vm.roots.isEmpty)
    #expect(vm.phase == .empty)
    #expect(vm.progress == 0)
}

@Test @MainActor func updateFromSnapshotSetsStreaming() async {
    let vm = TreeViewModel()
    let store = CategoryTreeStore()
    _ = await store.findOrCreatePath(["Books"])
    await store.incrementNoteCount(for: await store.findOrCreatePath(["Books"]))
    let snapshot = await store.snapshot()

    vm.totalNotes = 10
    vm.updateFromSnapshot(snapshot, notesProcessed: 5)

    #expect(vm.phase == .streaming)
    #expect(vm.roots.count == 1)
    #expect(vm.roots[0].name == "Books")
    #expect(vm.totalNotesProcessed == 5)
}

@Test @MainActor func progressCalculation() {
    let vm = TreeViewModel()
    vm.totalNotes = 100
    vm.totalNotesProcessed = 25

    #expect(vm.progress == 0.25)
}

@Test @MainActor func progressZeroWhenNoNotes() {
    let vm = TreeViewModel()
    #expect(vm.progress == 0)
}

@Test @MainActor func markCompleteChangesPhase() {
    let vm = TreeViewModel()
    vm.phase = .streaming
    vm.markComplete()
    #expect(vm.phase == .complete)
}

@Test @MainActor func toggleExpanded() async {
    let vm = TreeViewModel()
    let store = CategoryTreeStore()
    let id = await store.findOrCreatePath(["Books"])
    _ = await store.findOrCreatePath(["Books", "Fiction"])
    let snapshot = await store.snapshot()

    vm.totalNotes = 1
    vm.updateFromSnapshot(snapshot, notesProcessed: 1)

    // Initially expanded
    #expect(vm.roots[0].isExpanded == true)

    // Toggle
    vm.toggleExpanded(id)
    #expect(vm.roots[0].isExpanded == false)

    // Toggle back
    vm.toggleExpanded(id)
    #expect(vm.roots[0].isExpanded == true)
}

@Test @MainActor func selectCategory() {
    let vm = TreeViewModel()
    let testID = UUID()

    vm.selectCategory(testID)
    #expect(vm.selectedCategoryID == testID)

    vm.selectCategory(nil)
    #expect(vm.selectedCategoryID == nil)
}

@Test @MainActor func flattenedNodesIncludesChildren() async {
    let vm = TreeViewModel()
    let store = CategoryTreeStore()
    _ = await store.findOrCreatePath(["Books", "Fiction"])
    _ = await store.findOrCreatePath(["Books", "Non-Fiction"])
    _ = await store.findOrCreatePath(["Errands"])
    let snapshot = await store.snapshot()

    vm.totalNotes = 1
    vm.updateFromSnapshot(snapshot, notesProcessed: 1)

    let flattened = vm.flattenedNodes
    // Books (expanded) + Fiction + Non-Fiction + Errands = 4 nodes
    #expect(flattened.count == 4)
}

@Test @MainActor func flattenedNodesHidesCollapsedChildren() async {
    let vm = TreeViewModel()
    let store = CategoryTreeStore()
    let booksID = await store.findOrCreatePath(["Books"])
    _ = await store.findOrCreatePath(["Books", "Fiction"])
    _ = await store.findOrCreatePath(["Errands"])
    let snapshot = await store.snapshot()

    vm.totalNotes = 1
    vm.updateFromSnapshot(snapshot, notesProcessed: 1)

    // Collapse "Books"
    vm.toggleExpanded(booksID)

    let flattened = vm.flattenedNodes
    // Books (collapsed, Fiction hidden) + Errands = 2 nodes
    #expect(flattened.count == 2)
}

@Test @MainActor func mergePreservesExistingState() async {
    let vm = TreeViewModel()
    let store = CategoryTreeStore()

    // First update
    _ = await store.findOrCreatePath(["Books"])
    await store.incrementNoteCount(for: await store.findOrCreatePath(["Books"]))
    vm.totalNotes = 10
    vm.updateFromSnapshot(await store.snapshot(), notesProcessed: 1)

    let booksID = vm.roots[0].id
    vm.toggleExpanded(booksID) // collapse

    // Second update (adds more notes, shouldn't reset expanded state)
    await store.incrementNoteCount(for: await store.findOrCreatePath(["Books"]))
    vm.updateFromSnapshot(await store.snapshot(), notesProcessed: 2)

    #expect(vm.roots[0].isExpanded == false) // Should still be collapsed
    #expect(vm.roots[0].noteCount == 2)      // But count should update
}
