# SwiftTaskVIPER

A production-quality iOS Task Manager app built entirely with the **VIPER architecture**.  
No Firebase. No sign-in. No cloud dependency. All data stored **100% locally** on-device.

---

## Architecture — VIPER

Every screen is a self-contained VIPER module:

```
Module/
├── View         — UIViewController: renders UI, forwards events to Presenter
├── Interactor   — Business logic, data mutations via TaskStore
├── Presenter    — Bridges View ↔ Interactor ↔ Router; no UIKit imports
├── Entity       — Task model (plain Swift struct)
└── Router       — Navigation & module assembly (acts as a DI container)
```

### Flow Diagram

```
User Action
    │
    ▼
[View] ──────────► [Presenter] ──────────► [Interactor]
                        ▲                       │
                        │                       ▼
                   [Router]             [TaskStore / Entity]
                        │                       │
                        ▼                       ▼
                  Navigation            [Presenter] ◄── callback
```

All dependencies flow inward via **protocols** — every layer is independently testable.

---

## Modules

| Module        | Responsibility                              |
|---------------|---------------------------------------------|
| `TaskList`    | Displays tasks with filter + search         |
| `AddTask`     | Form to create a new task                   |
| `TaskDetail`  | Full task view, complete/delete actions      |

---

## Local Storage

Uses `TaskStore` — a `UserDefaults`-backed persistence layer with Combine publishers.  
No Firebase, no CloudKit, no network calls. Works fully offline.

```swift
// Save a task
try TaskStore.shared.save(task)

// Fetch filtered
let activeTasks = TaskStore.shared.filtered(by: .active)

// Subscribe to live updates
TaskStore.shared.tasksPublisher
    .sink { tasks in updateUI(tasks) }
    .store(in: &cancellables)
```

---

## Features

- ✅ Full VIPER — clean separation, protocol-driven contracts
- ✅ Create, read, complete, delete tasks
- ✅ Priority levels (Low / Medium / High) with color coding
- ✅ Due date with overdue highlighting
- ✅ Tags support
- ✅ Search (title, description, tags)
- ✅ Filter bar (All / Active / Completed / High Priority)
- ✅ Combine-powered reactive data layer
- ✅ Zero third-party dependencies
- ✅ 100% local — no Firebase, no login, works offline

---

## Project Structure

```
SwiftTaskVIPER/
├── Core/
│   ├── Models/
│   │   └── Task.swift              # Entity: Task, TaskPriority, TaskFilter
│   └── Persistence/
│       └── TaskStore.swift         # Local storage (UserDefaults + Combine)
└── Modules/
    ├── TaskList/
    │   └── TaskListVIPER.swift     # View + Presenter + Interactor + Router + Cell
    ├── AddTask/
    │   └── AddTaskVIPER.swift      # Full VIPER add-task flow
    └── TaskDetail/
        └── TaskDetailVIPER.swift   # Detail + complete + delete
```

---

## Getting Started

1. Clone the repository
2. Open `SwiftTaskVIPER.xcodeproj` (or create one and drag in `Sources/`)
3. Set deployment target to **iOS 16+**
4. Run on simulator or device — no setup, no credentials needed

```swift
// AppDelegate / SceneDelegate entry point
let rootVC = TaskListRouter.build()
window?.rootViewController = rootVC
```

---

## Testing

Each VIPER layer is protocol-isolated. To test a Presenter:

```swift
final class TaskListPresenterTests: XCTestCase {
    func test_viewDidLoad_fetchesTasks() {
        let mockInteractor = MockTaskListInteractor()
        let mockRouter     = MockTaskListRouter()
        let presenter      = TaskListPresenter(interactor: mockInteractor, router: mockRouter)

        presenter.viewDidLoad()

        XCTAssertTrue(mockInteractor.fetchTasksCalled)
    }
}
```

---

## Requirements

- iOS 16.0+
- Swift 5.9+
- Xcode 15+
- No external dependencies

---

## Author

**Pratik Joshi** — Sr. iOS Developer  
[LinkedIn](https://www.linkedin.com/in/pratik-joshi-ios) · [Portfolio](https://portfolios-eight-eosin.vercel.app)

---

## License

MIT
