// TaskDetailVIPER.swift
// SwiftTaskVIPER — Modules/TaskDetail

import UIKit

// MARK: ─── CONTRACTS ───────────────────────────────────────────────────────────

protocol TaskDetailPresenterInput: AnyObject {
    func viewDidLoad()
    func didTapComplete()
    func didTapDelete()
}

protocol TaskDetailViewOutput: AnyObject {
    func displayTask(_ task: Task)
    func displayError(_ message: String)
    func popView()
}

protocol TaskDetailInteractorInput: AnyObject {
    func fetchTask()
    func toggleComplete()
    func deleteTask()
}

protocol TaskDetailInteractorOutput: AnyObject {
    func didUpdateTask(_ task: Task)
    func didDeleteTask()
    func didFail(_ error: Error)
}

protocol TaskDetailRouterProtocol: AnyObject {
    func pop()
}

// MARK: ─── ROUTER ──────────────────────────────────────────────────────────────

final class TaskDetailRouter: TaskDetailRouterProtocol {
    weak var viewController: UIViewController?

    static func build(task: Task, onUpdate: @escaping () -> Void) -> UIViewController {
        let interactor = TaskDetailInteractor(task: task, store: TaskStore.shared, onUpdate: onUpdate)
        let router     = TaskDetailRouter()
        let presenter  = TaskDetailPresenter(interactor: interactor, router: router)
        interactor.output = presenter
        let vc = TaskDetailViewController(presenter: presenter)
        presenter.view = vc
        router.viewController = vc
        return vc
    }

    func pop() { viewController?.navigationController?.popViewController(animated: true) }
}

// MARK: ─── INTERACTOR ──────────────────────────────────────────────────────────

final class TaskDetailInteractor: TaskDetailInteractorInput {
    weak var output: TaskDetailInteractorOutput?
    private var task: Task
    private let store: TaskStoreProtocol
    private let onUpdate: () -> Void

    init(task: Task, store: TaskStoreProtocol, onUpdate: @escaping () -> Void) {
        self.task     = task
        self.store    = store
        self.onUpdate = onUpdate
    }

    func fetchTask() { output?.didUpdateTask(task) }

    func toggleComplete() {
        let updated = Task(
            id: task.id, title: task.title, description: task.description,
            priority: task.priority, isCompleted: !task.isCompleted,
            dueDate: task.dueDate, tags: task.tags
        )
        do {
            try store.update(updated)
            task = updated
            onUpdate()
            output?.didUpdateTask(task)
        } catch {
            output?.didFail(error)
        }
    }

    func deleteTask() {
        do {
            try store.delete(id: task.id)
            onUpdate()
            output?.didDeleteTask()
        } catch {
            output?.didFail(error)
        }
    }
}

// MARK: ─── PRESENTER ───────────────────────────────────────────────────────────

final class TaskDetailPresenter: TaskDetailPresenterInput, TaskDetailInteractorOutput {
    weak var view: TaskDetailViewOutput?
    private let interactor: TaskDetailInteractorInput
    private let router: TaskDetailRouterProtocol

    init(interactor: TaskDetailInteractorInput, router: TaskDetailRouterProtocol) {
        self.interactor = interactor
        self.router     = router
    }

    func viewDidLoad()       { interactor.fetchTask() }
    func didTapComplete()    { interactor.toggleComplete() }
    func didTapDelete()      { interactor.deleteTask() }

    func didUpdateTask(_ task: Task) { view?.displayTask(task) }
    func didDeleteTask()             { view?.popView() }
    func didFail(_ error: Error)     { view?.displayError(error.localizedDescription) }
}

// MARK: ─── VIEW ────────────────────────────────────────────────────────────────

final class TaskDetailViewController: UIViewController, TaskDetailViewOutput {
    private let presenter: TaskDetailPresenterInput

    private let titleLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 24, weight: .bold)
        l.numberOfLines = 0
        return l
    }()

    private let priorityBadge: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 13, weight: .semibold)
        l.layer.cornerRadius = 8
        l.clipsToBounds = true
        l.textAlignment = .center
        return l
    }()

    private let descriptionLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 16)
        l.textColor = .secondaryLabel
        l.numberOfLines = 0
        return l
    }()

    private let dueDateLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 14)
        l.textColor = .secondaryLabel
        return l
    }()

    private let tagsLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 14)
        l.textColor = .tertiaryLabel
        return l
    }()

    private let statusLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 15, weight: .semibold)
        return l
    }()

    private lazy var completeButton: UIButton = {
        var config = UIButton.Configuration.filled()
        config.cornerStyle = .large
        let b = UIButton(configuration: config)
        b.addTarget(self, action: #selector(completeTapped), for: .touchUpInside)
        return b
    }()

    init(presenter: TaskDetailPresenterInput) {
        self.presenter = presenter
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground
        setupLayout()
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .trash, target: self, action: #selector(deleteTapped)
        )
        navigationItem.rightBarButtonItem?.tintColor = .systemRed
        presenter.viewDidLoad()
    }

    private func setupLayout() {
        let stack = UIStackView(arrangedSubviews: [
            titleLabel, priorityBadge, descriptionLabel, dueDateLabel, tagsLabel, statusLabel,
            UIView(), completeButton
        ])
        stack.axis    = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setCustomSpacing(24, after: statusLabel)

        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            completeButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }

    // MARK: TaskDetailViewOutput

    func displayTask(_ task: Task) {
        DispatchQueue.main.async {
            self.title = task.priority.emoji

            self.titleLabel.text = task.title

            self.priorityBadge.text = "  \(task.priority.title) Priority  "
            switch task.priority {
            case .low:    self.priorityBadge.backgroundColor = .systemGreen.withAlphaComponent(0.2); self.priorityBadge.textColor = .systemGreen
            case .medium: self.priorityBadge.backgroundColor = .systemYellow.withAlphaComponent(0.2); self.priorityBadge.textColor = .systemOrange
            case .high:   self.priorityBadge.backgroundColor = .systemRed.withAlphaComponent(0.2); self.priorityBadge.textColor = .systemRed
            }

            self.descriptionLabel.text   = task.description.isEmpty ? "No description." : task.description
            self.tagsLabel.text          = task.tags.isEmpty ? "" : "🏷 \(task.tags.joined(separator: ", "))"

            if let due = task.dueDate {
                let f = DateFormatter(); f.dateStyle = .long
                self.dueDateLabel.text  = "📅 Due: \(f.string(from: due))"
                self.dueDateLabel.textColor = task.isOverdue ? .systemRed : .secondaryLabel
            } else {
                self.dueDateLabel.text = ""
            }

            self.statusLabel.text       = task.isCompleted ? "✅ Completed" : "⏳ In Progress"
            self.statusLabel.textColor  = task.isCompleted ? .systemGreen : .systemOrange

            var config = self.completeButton.configuration ?? UIButton.Configuration.filled()
            config.title = task.isCompleted ? "Mark as Incomplete" : "Mark as Complete"
            config.baseBackgroundColor = task.isCompleted ? .systemGray : .systemGreen
            self.completeButton.configuration = config
        }
    }

    func displayError(_ message: String) {
        let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    func popView() {
        DispatchQueue.main.async { self.navigationController?.popViewController(animated: true) }
    }

    @objc private func completeTapped() { presenter.didTapComplete() }

    @objc private func deleteTapped() {
        let alert = UIAlertController(title: "Delete Task", message: "Are you sure? This cannot be undone.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in self?.presenter.didTapDelete() })
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        present(alert, animated: true)
    }
}
