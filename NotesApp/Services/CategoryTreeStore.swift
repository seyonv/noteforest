import Foundation

// TREE MUTATION PROTOCOL:
//
//   All mutations go through this actor to prevent
//   duplicate categories from concurrent API responses.
//
//   CategorizationEngine (4 parallel tasks)
//       │  │  │  │
//       └──┴──┴──┘
//            │
//            ▼  (serial via actor)
//   CategoryTreeStore
//       │
//       ├── findOrCreatePath(["Books", "Fiction"])
//       │   ├── "Books" exists? → use it
//       │   │   └── "Fiction" exists under Books? → use it
//       │   └── "Books" missing? → create it, then create "Fiction"
//       │
//       └── Return CategoryPath (array of node IDs)

actor CategoryTreeStore {
    struct TreeNode: Identifiable, Sendable {
        let id: UUID
        let name: String
        let depth: Int
        var children: [TreeNode]
        var noteCount: Int

        init(name: String, depth: Int) {
            self.id = UUID()
            self.name = name
            self.depth = depth
            self.children = []
            self.noteCount = 0
        }
    }

    private(set) var roots: [TreeNode] = []
    private(set) var totalNotes: Int = 0

    /// Find or create a category path, returning the leaf node ID.
    /// Thread-safe: only one caller at a time (actor isolation).
    func findOrCreatePath(_ path: [String]) -> UUID {
        guard !path.isEmpty else {
            return findOrCreatePath(["Other"])
        }

        let clampedPath = Array(path.prefix(CategoryNode.maxDepth + 1))

        // Walk the path depth by depth, creating missing nodes
        for depth in 0..<clampedPath.count {
            let partialPath = Array(clampedPath.prefix(depth + 1))
            if findNode(at: partialPath) == nil {
                let newNode = TreeNode(name: clampedPath[depth], depth: depth)
                insertNode(newNode, at: clampedPath, depth: depth)
            }
        }

        // Return the leaf node's ID
        return findNode(at: clampedPath)!.id
    }

    private func findNode(at path: [String]) -> TreeNode? {
        var nodes = roots
        var found: TreeNode?
        for name in path {
            guard let node = nodes.first(where: { $0.name.lowercased() == name.lowercased() }) else {
                return nil
            }
            found = node
            nodes = node.children
        }
        return found
    }

    /// Record that a note was assigned to a category.
    func incrementNoteCount(for nodeID: UUID) {
        incrementInRoots(nodeID: nodeID, nodes: &roots)
        totalNotes += 1
    }

    /// Get a serialized representation of the tree for LLM context.
    func serializedTree() -> String {
        var lines: [String] = []
        for root in roots {
            serializeNode(root, indent: 0, into: &lines)
        }
        return lines.joined(separator: "\n")
    }

    /// Get a snapshot of the current tree state.
    func snapshot() -> [TreeNode] {
        roots
    }

    // MARK: - Private

    private func insertNode(_ node: TreeNode, at path: [String], depth: Int) {
        if depth == 0 {
            roots.append(node)
            return
        }

        // Find parent and insert
        insertIntoTree(node, parentPath: Array(path.prefix(depth)), nodes: &roots)
    }

    private func insertIntoTree(_ node: TreeNode, parentPath: [String], nodes: inout [TreeNode]) {
        guard let firstName = parentPath.first else { return }

        for i in nodes.indices {
            if nodes[i].name.lowercased() == firstName.lowercased() {
                if parentPath.count == 1 {
                    nodes[i].children.append(node)
                } else {
                    insertIntoTree(node, parentPath: Array(parentPath.dropFirst()), nodes: &nodes[i].children)
                }
                return
            }
        }
    }

    private func incrementInRoots(nodeID: UUID, nodes: inout [TreeNode]) {
        for i in nodes.indices {
            if nodes[i].id == nodeID {
                nodes[i].noteCount += 1
                return
            }
            incrementInRoots(nodeID: nodeID, nodes: &nodes[i].children)
        }
    }

    private func serializeNode(_ node: TreeNode, indent: Int, into lines: inout [String]) {
        let prefix = String(repeating: "  ", count: indent)
        lines.append("\(prefix)\(node.name) (\(node.noteCount))")
        for child in node.children {
            serializeNode(child, indent: indent + 1, into: &lines)
        }
    }
}
