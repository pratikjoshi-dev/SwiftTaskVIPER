// Task.swift
// SwiftTaskVIPER — Core/Models

import Foundation

// MARK: - Priority

public enum TaskPriority: Int, Codable, CaseIterable {
    case low = 0
    case medium = 1
    case high = 2

    var title: String {
        switch self {
        case .low:    return "Low"
        case .medium: return "Medium"
        case .high:   return "High"
        }
    }

    var emoji: String {
        switch self {
        case .low:    return "🟢"
        case .medium: return "🟡"
        case .high:   return "🔴"
        }
    }
}

// MARK: - Task

public struct Task: Identifiable, Codable, Equatable {
    public let id: UUID
    public var title: String
    public var description: String
    public var priority: TaskPriority
    public var isCompleted: Bool
    public var dueDate: Date?
    public var createdAt: Date
    public var updatedAt: Date
    public var tags: [String]

    public init(
        id: UUID = UUID(),
        title: String,
        description: String = "",
        priority: TaskPriority = .medium,
        isCompleted: Bool = false,
        dueDate: Date? = nil,
        tags: [String] = []
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.priority = priority
        self.isCompleted = isCompleted
        self.dueDate = dueDate
        self.createdAt = Date()
        self.updatedAt = Date()
        self.tags = tags
    }

    public var isOverdue: Bool {
        guard let due = dueDate, !isCompleted else { return false }
        return due < Date()
    }
}

// MARK: - Task Filter

public enum TaskFilter: String, CaseIterable {
    case all       = "All"
    case active    = "Active"
    case completed = "Completed"
    case overdue   = "Overdue"
    case high      = "High Priority"
}
