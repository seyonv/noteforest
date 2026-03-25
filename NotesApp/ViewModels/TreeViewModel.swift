import SwiftUI

// TREE VIEW STATE MACHINE:
//
//   Empty ──(import starts)──▶ Streaming ──(import done)──▶ Complete
//     │                            │                           │
//     │   nodes appear with        │   tree settles,           │
//     │   .inserting animation     │   all nodes .visible      │
//     └────────────────────────────┴───────────────────────────┘
//                                  │
//                           User interaction:
//                           expand/collapse, select

enum TreePhase: Equatable {
    case empty
    case streaming
    case complete
}

struct TreeNodeState: Identifiable, Equatable {
    let id: UUID
    let name: String
    let depth: Int
    var noteCount: Int
    var children: [TreeNodeState]
    var isExpanded: Bool
    var isNew: Bool  // briefly true when just inserted, drives glow animation

    static func == (lhs: TreeNodeState, rhs: TreeNodeState) -> Bool {
        lhs.id == rhs.id && lhs.noteCount == rhs.noteCount &&
        lhs.isExpanded == rhs.isExpanded && lhs.isNew == rhs.isNew &&
        lhs.children == rhs.children
    }
}

@Observable
@MainActor
final class TreeViewModel {
    var roots: [TreeNodeState] = []
    var phase: TreePhase = .empty
    var selectedCategoryID: UUID?
    var totalNotesProcessed: Int = 0
    var totalNotes: Int = 0

    var progress: Double {
        guard totalNotes > 0 else { return 0 }
        return Double(totalNotesProcessed) / Double(totalNotes)
    }

    // MARK: - Update from engine snapshots

    func updateFromSnapshot(_ snapshot: [CategoryTreeStore.TreeNode], notesProcessed: Int) {
        if phase == .empty { phase = .streaming }
        totalNotesProcessed = notesProcessed

        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            roots = mergeNodes(old: roots, new: snapshot.map { convertNode($0) })
        }

        // Clear "new" flags after a delay
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            clearNewFlags()
        }
    }

    func markComplete() {
        withAnimation(.easeInOut(duration: 0.3)) {
            phase = .complete
            expandAll()
        }
    }

    func toggleExpanded(_ nodeID: UUID) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            toggleInNodes(nodeID, nodes: &roots)
        }
    }

    func selectCategory(_ nodeID: UUID?) {
        selectedCategoryID = nodeID
    }

    // MARK: - Flattened list for rendering

    var flattenedNodes: [(node: TreeNodeState, isLast: Bool, parentConnectors: [Bool])] {
        var result: [(TreeNodeState, Bool, [Bool])] = []
        flattenNodes(roots, parentConnectors: [], into: &result)
        return result
    }

    // MARK: - Private

    private func convertNode(_ storeNode: CategoryTreeStore.TreeNode) -> TreeNodeState {
        TreeNodeState(
            id: storeNode.id,
            name: storeNode.name,
            depth: storeNode.depth,
            noteCount: storeNode.noteCount,
            children: storeNode.children.map { convertNode($0) },
            isExpanded: true,
            isNew: true
        )
    }

    private func mergeNodes(old: [TreeNodeState], new: [TreeNodeState]) -> [TreeNodeState] {
        var merged: [TreeNodeState] = []
        for newNode in new {
            if let existing = old.first(where: { $0.id == newNode.id }) {
                var node = existing
                let countChanged = node.noteCount != newNode.noteCount
                node.noteCount = newNode.noteCount
                node.children = mergeNodes(old: existing.children, new: newNode.children)
                node.isNew = countChanged
                merged.append(node)
            } else {
                // Brand new node
                merged.append(newNode)
            }
        }
        return merged
    }

    private func clearNewFlags() {
        withAnimation(.easeOut(duration: 0.3)) {
            clearNewInNodes(&roots)
        }
    }

    private func clearNewInNodes(_ nodes: inout [TreeNodeState]) {
        for i in nodes.indices {
            nodes[i].isNew = false
            clearNewInNodes(&nodes[i].children)
        }
    }

    private func toggleInNodes(_ nodeID: UUID, nodes: inout [TreeNodeState]) {
        for i in nodes.indices {
            if nodes[i].id == nodeID {
                nodes[i].isExpanded.toggle()
                return
            }
            toggleInNodes(nodeID, nodes: &nodes[i].children)
        }
    }

    private func expandAll() {
        expandInNodes(&roots)
    }

    private func expandInNodes(_ nodes: inout [TreeNodeState]) {
        for i in nodes.indices {
            nodes[i].isExpanded = true
            expandInNodes(&nodes[i].children)
        }
    }

    private func flattenNodes(
        _ nodes: [TreeNodeState],
        parentConnectors: [Bool],
        into result: inout [(TreeNodeState, Bool, [Bool])]
    ) {
        for (index, node) in nodes.enumerated() {
            let isLast = index == nodes.count - 1
            result.append((node, isLast, parentConnectors))
            if node.isExpanded && !node.children.isEmpty {
                flattenNodes(
                    node.children,
                    parentConnectors: parentConnectors + [!isLast],
                    into: &result
                )
            }
        }
    }
}
