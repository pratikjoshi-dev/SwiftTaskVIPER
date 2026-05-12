// TaskStore.swift
// SwiftTaskVIPER — Core/Persistence
//
// Pure local storage using UserDefaults + JSON encoding.
// No Firebase, no CloudKit, no sign-in required.

import Foundation
import Combine

// MARK: - TaskStoreProtocol

public protocol TaskStoreProtocol {
    var tasksPublisher: AnyPublisher<[Task], Never> { get }
    func fetchAll() -> [Task]
    func save(_ task: Task) throws
    func update(_ task: Task) throws
    func delete(id: UUID) throws
    func deleteAll() throws
}

// MARK: - TaskStore

public final class TaskStore: TaskStoreProtocol {

    // MARK: - Properties

    public static let shared = TaskStore()

    private let storageKey = "com.swifttaskviper.tasks"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    private let subject = CurrentValueSubject<[Task], Never>([])
    public var tasksPublisher: AnyPublisher<[Task], Never> {
        subject.eraseToAnyPublisher()
    }

    // MARK: - Init

    public init(storageKey: String? = nil) {
        if let key = storageKey {
            // allow injection for testing
            _ = key
        }
        subject.send(fetchAll())
    }

    // MARK: - CRUD

    public func fetchAll() -> [Task] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let tasks = try? decoder.decode([Task].self, from: data) else {
            return []
        }
        return tasks.sorted { $0.createdAt > $1.createdAt }
    }

    public func save(_ task: Task) throws {
        var tasks = fetchAll()
        guard !tasks.contains(where: { $0.id == task.id }) else {
            throw TaskStoreError.duplicateID
        }
        tasks.append(task)
        try persist(tasks)
    }

    public func update(_ task: Task) throws {
        var tasks = fetchAll()
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else {
            throw TaskStoreError.notFound
        }
        var updated = task
        updated = Task(
            id: task.id,
            title: task.title,
            description: task.description,
            priority: task.priority,
            isCompleted: task.isCompleted,
            dueDate: task.dueDate,
            tags: task.tags
        )
        tasks[index] = updated
        try persist(tasks)
    }

    public func delete(id: UUID) throws {
        var tasks = fetchAll()
        let initialCount = tasks.count
        tasks.removeAll { $0.id == id }
        guard tasks.count < initialCount else { throw TaskStoreError.notFound }
        try persist(tasks)
    }

    public func deleteAll() throws {
        try persist([])
    }

    // MARK: - Helpers

    public func filtered(by filter: TaskFilter) -> [Task] {
        let all = fetchAll()
        switch filter {
        case .all:       return all
        case .active:    return all.filter { !$0.isCompleted }
        case .completed: return all.filter { $0.isCompleted }
        case .overdue:   return all.filter { $0.isOverdue }
        case .high:      return all.filter { $0.priority == .high && !$0.isCompleted }
        }
    }

    private func persist(_ tasks: [Task]) throws {
        let data = try encoder.encode(tasks)
        UserDefaults.standard.set(data, forKey: storageKey)
        subject.send(tasks.sorted { $0.createdAt > $1.createdAt })
    }
}

// MARK: - Errors

public enum TaskStoreError: Error, LocalizedError {
    case duplicateID
    case notFound
    case encodingFailed
    case decodingFailed

    public var errorDescription: String? {
        switch self {
        case .duplicateID:     return "A task with this ID already exists."
        case .notFound:        return "Task not found."
        case .encodingFailed:  return "Failed to save task data."
        case .decodingFailed:  return "Failed to read task data."
        }
    }
}
