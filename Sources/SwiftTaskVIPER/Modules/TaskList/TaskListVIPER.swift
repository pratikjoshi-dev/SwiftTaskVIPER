// TaskListVIPER.swift
// SwiftTaskVIPER — Modules/TaskList
//
// Full VIPER implementation for the Task List screen.
// View → Presenter → Interactor → Entity (Task)
//                              ↑
//                           Router

import SwiftUI
import Combine

// MARK: ─── CONTRACTS ───────────────────────────────────────────────────────────

/// View → Presenter
protocol TaskListPresenterInput: AnyObject {
    func viewDidLoad()
    func didSelectFilter(_ filter: TaskFilter)
    func didTapAddTask()
    func didToggleComplete(task: Task)
    func didDeleteTask(id: UUID)
    func didTapTask(_ task: Task)
    func didSearchChange(_ query: String)
}

/// Presenter → View
protocol TaskListViewOutput: AnyObject {
    func displayTasks(_ tasks: [Task])
    func displayError(_ message: String)
    func displayLoading(_ isLoading: Bool)
}

/// Presenter → Interactor
protocol TaskListInteractorInput: AnyObject {
    func fetchTasks(filter: TaskFilter, query: String)
    func toggleComplete(task: Task)
    func deleteTask(id: UUID)
}

/// Interactor → Presenter
protocol TaskListInteractorOutput: AnyObject {
    func didFetchTasks(_ tasks: [Task])
    func didFailWithError(_ error: Error)
    func didUpdateTask()
}

/// Presenter → Router
protocol TaskListRouterProtocol: AnyObject {
    func navigateToAddTask(from presenter: TaskListPresenterInput)
    func navigateToTaskDetail(_ task: Task, from presenter: TaskListPresenterInput)
}

// MARK: ─── ROUTER ──────────────────────────────────────────────────────────────

final class TaskListRouter: TaskListRouterProtocol {

    weak var navigationController: UINavigationController?

    static func build(store: TaskStoreProtocol = TaskStore.shared) -> UIViewController {
        let interactor = TaskListInteractor(store: store)
        let router     = TaskListRouter()
        let presenter  = TaskListPresenter(interactor: interactor, router: router)

        interactor.output = presenter

        let view = TaskListViewController(presenter: presenter)
        presenter.view = view

        let nav = UINavigationController(rootViewController: view)
        router.navigationController = nav
        return nav
    }

    func navigateToAddTask(from presenter: TaskListPresenterInput) {
        let vc = AddTaskRouter.build { [weak presenter] _ in
            presenter?.viewDidLoad()
        }
        navigationController?.present(vc, animated: true)
    }

    func navigateToTaskDetail(_ task: Task, from presenter: TaskListPresenterInput) {
        let vc = TaskDetailRouter.build(task: task) { [weak presenter] in
            presenter?.viewDidLoad()
        }
        navigationController?.pushViewController(vc, animated: true)
    }
}

// MARK: ─── INTERACTOR ──────────────────────────────────────────────────────────

final class TaskListInteractor: TaskListInteractorInput {
    weak var output: TaskListInteractorOutput?
    private let store: TaskStoreProtocol
    private var cancellables = Set<AnyCancellable>()

    init(store: TaskStoreProtocol) {
        self.store = store
    }

    func fetchTasks(filter: TaskFilter, query: String) {
        var tasks = store.filtered(by: filter)
        if !query.isEmpty {
            tasks = tasks.filter {
                $0.title.localizedCaseInsensitiveContains(query) ||
                $0.description.localizedCaseInsensitiveContains(query) ||
                $0.tags.contains(where: { $0.localizedCaseInsensitiveContains(query) })
            }
        }
        output?.didFetchTasks(tasks)
    }

    func toggleComplete(task: Task) {
        var updated = task
        updated = Task(
            id: task.id, title: task.title, description: task.description,
            priority: task.priority, isCompleted: !task.isCompleted,
            dueDate: task.dueDate, tags: task.tags
        )
        do {
            try store.update(updated)
            output?.didUpdateTask()
        } catch {
            output?.didFailWithError(error)
        }
    }

    func deleteTask(id: UUID) {
        do {
            try store.delete(id: id)
            output?.didUpdateTask()
        } catch {
            output?.didFailWithError(error)
        }
    }
}

// MARK: ─── PRESENTER ───────────────────────────────────────────────────────────

final class TaskListPresenter: TaskListPresenterInput, TaskListInteractorOutput {
    weak var view: TaskListViewOutput?
    private let interactor: TaskListInteractorInput
    private let router: TaskListRouterProtocol

    private var currentFilter: TaskFilter = .all
    private var searchQuery: String = ""

    init(interactor: TaskListInteractorInput, router: TaskListRouterProtocol) {
        self.interactor = interactor
        self.router = router
    }

    // MARK: Presenter Input

    func viewDidLoad() {
        view?.displayLoading(true)
        interactor.fetchTasks(filter: currentFilter, query: searchQuery)
    }

    func didSelectFilter(_ filter: TaskFilter) {
        currentFilter = filter
        interactor.fetchTasks(filter: filter, query: searchQuery)
    }

    func didTapAddTask() {
        router.navigateToAddTask(from: self)
    }

    func didToggleComplete(task: Task) {
        interactor.toggleComplete(task: task)
    }

    func didDeleteTask(id: UUID) {
        interactor.deleteTask(id: id)
    }

    func didTapTask(_ task: Task) {
        router.navigateToTaskDetail(task, from: self)
    }

    func didSearchChange(_ query: String) {
        searchQuery = query
        interactor.fetchTasks(filter: currentFilter, query: query)
    }

    // MARK: Interactor Output

    func didFetchTasks(_ tasks: [Task]) {
        view?.displayLoading(false)
        view?.displayTasks(tasks)
    }

    func didFailWithError(_ error: Error) {
        view?.displayLoading(false)
        view?.displayError(error.localizedDescription)
    }

    func didUpdateTask() {
        interactor.fetchTasks(filter: currentFilter, query: searchQuery)
    }
}

// MARK: ─── VIEW ────────────────────────────────────────────────────────────────

final class TaskListViewController: UIViewController, TaskListViewOutput {
    private let presenter: TaskListPresenterInput
    private var tasks: [Task] = []

    // UI
    private lazy var tableView: UITableView = {
        let t = UITableView(frame: .zero, style: .insetGrouped)
        t.translatesAutoresizingMaskIntoConstraints = false
        t.register(TaskCell.self, forCellReuseIdentifier: TaskCell.reuseID)
        t.delegate   = self
        t.dataSource = self
        return t
    }()

    private lazy var filterControl: UISegmentedControl = {
        let items = [TaskFilter.all, .active, .completed, .high].map { $0.rawValue }
        let sc = UISegmentedControl(items: items)
        sc.selectedSegmentIndex = 0
        sc.addTarget(self, action: #selector(filterChanged), for: .valueChanged)
        return sc
    }()

    private lazy var searchController: UISearchController = {
        let sc = UISearchController(searchResultsController: nil)
        sc.searchResultsUpdater = self
        sc.obscuresBackgroundDuringPresentation = false
        sc.searchBar.placeholder = "Search tasks..."
        return sc
    }()

    private let activityIndicator = UIActivityIndicatorView(style: .medium)
    private let emptyLabel: UILabel = {
        let l = UILabel()
        l.text = "No tasks yet.\nTap + to add one."
        l.numberOfLines = 0
        l.textAlignment = .center
        l.textColor = .secondaryLabel
        l.font = .systemFont(ofSize: 17, weight: .medium)
        return l
    }()

    init(presenter: TaskListPresenterInput) {
        self.presenter = presenter
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        presenter.viewDidLoad()
    }

    private func setupUI() {
        title = "My Tasks"
        view.backgroundColor = .systemGroupedBackground
        navigationController?.navigationBar.prefersLargeTitles = true
        navigationItem.searchController = searchController

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .add, target: self, action: #selector(addTapped)
        )

        let filterWrapper = UIView()
        filterWrapper.addSubview(filterControl)
        filterControl.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            filterControl.topAnchor.constraint(equalTo: filterWrapper.topAnchor, constant: 8),
            filterControl.bottomAnchor.constraint(equalTo: filterWrapper.bottomAnchor, constant: -8),
            filterControl.leadingAnchor.constraint(equalTo: filterWrapper.leadingAnchor, constant: 16),
            filterControl.trailingAnchor.constraint(equalTo: filterWrapper.trailingAnchor, constant: -16)
        ])
        tableView.tableHeaderView = filterWrapper
        filterWrapper.frame = CGRect(x: 0, y: 0, width: view.bounds.width, height: 52)

        view.addSubview(tableView)
        view.addSubview(activityIndicator)
        view.addSubview(emptyLabel)

        tableView.translatesAutoresizingMaskIntoConstraints = false
        activityIndicator.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            tableView.topAnchor.constraint(equalTo: view.topAnchor),
            tableView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tableView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tableView.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            activityIndicator.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: view.centerYAnchor),

            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 32),
            emptyLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -32)
        ])
    }

    // MARK: ViewOutput

    func displayTasks(_ tasks: [Task]) {
        self.tasks = tasks
        DispatchQueue.main.async {
            self.tableView.reloadData()
            self.emptyLabel.isHidden = !tasks.isEmpty
        }
    }

    func displayError(_ message: String) {
        DispatchQueue.main.async {
            let alert = UIAlertController(title: "Error", message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            self.present(alert, animated: true)
        }
    }

    func displayLoading(_ isLoading: Bool) {
        DispatchQueue.main.async {
            isLoading ? self.activityIndicator.startAnimating() : self.activityIndicator.stopAnimating()
        }
    }

    // MARK: Actions

    @objc private func addTapped() { presenter.didTapAddTask() }

    @objc private func filterChanged() {
        let filters: [TaskFilter] = [.all, .active, .completed, .high]
        let selected = filters[filterControl.selectedSegmentIndex]
        presenter.didSelectFilter(selected)
    }
}

// MARK: - TableView DataSource & Delegate

extension TaskListViewController: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { tasks.count }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: TaskCell.reuseID, for: indexPath) as! TaskCell
        cell.configure(with: tasks[indexPath.row])
        cell.onToggle = { [weak self] task in self?.presenter.didToggleComplete(task: task) }
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        presenter.didTapTask(tasks[indexPath.row])
    }

    func tableView(_ tableView: UITableView, trailingSwipeActionsConfigurationForRowAt indexPath: IndexPath) -> UISwipeActionsConfiguration? {
        let delete = UIContextualAction(style: .destructive, title: "Delete") { [weak self] _, _, completion in
            guard let self else { return }
            self.presenter.didDeleteTask(id: self.tasks[indexPath.row].id)
            completion(true)
        }
        delete.image = UIImage(systemName: "trash")
        return UISwipeActionsConfiguration(actions: [delete])
    }

    func tableView(_ tableView: UITableView, heightForRowAt indexPath: IndexPath) -> CGFloat { UITableView.automaticDimension }
    func tableView(_ tableView: UITableView, estimatedHeightForRowAt indexPath: IndexPath) -> CGFloat { 80 }
}

// MARK: - SearchResultsUpdating

extension TaskListViewController: UISearchResultsUpdating {
    func updateSearchResults(for searchController: UISearchController) {
        presenter.didSearchChange(searchController.searchBar.text ?? "")
    }
}

// MARK: - TaskCell

final class TaskCell: UITableViewCell {
    static let reuseID = "TaskCell"
    var onToggle: ((Task) -> Void)?
    private var task: Task?

    private let priorityDot: UIView = {
        let v = UIView()
        v.layer.cornerRadius = 5
        v.translatesAutoresizingMaskIntoConstraints = false
        return v
    }()

    private let titleLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 16, weight: .semibold)
        l.numberOfLines = 2
        return l
    }()

    private let subtitleLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 13)
        l.textColor = .secondaryLabel
        return l
    }()

    private let checkButton: UIButton = {
        let b = UIButton(type: .system)
        b.translatesAutoresizingMaskIntoConstraints = false
        return b
    }()

    private let dueDateLabel: UILabel = {
        let l = UILabel()
        l.font = .systemFont(ofSize: 12)
        return l
    }()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        setupLayout()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func setupLayout() {
        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, dueDateLabel])
        stack.axis = .vertical
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(priorityDot)
        contentView.addSubview(stack)
        contentView.addSubview(checkButton)

        checkButton.addTarget(self, action: #selector(toggleTapped), for: .touchUpInside)

        NSLayoutConstraint.activate([
            priorityDot.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            priorityDot.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            priorityDot.widthAnchor.constraint(equalToConstant: 10),
            priorityDot.heightAnchor.constraint(equalToConstant: 10),

            stack.leadingAnchor.constraint(equalTo: priorityDot.trailingAnchor, constant: 10),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12),
            stack.trailingAnchor.constraint(equalTo: checkButton.leadingAnchor, constant: -8),

            checkButton.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            checkButton.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            checkButton.widthAnchor.constraint(equalToConstant: 28),
            checkButton.heightAnchor.constraint(equalToConstant: 28)
        ])
    }

    func configure(with task: Task) {
        self.task = task

        let attrs: [NSAttributedString.Key: Any] = task.isCompleted
            ? [.strikethroughStyle: NSUnderlineStyle.single.rawValue, .foregroundColor: UIColor.tertiaryLabel]
            : [:]
        titleLabel.attributedText = NSAttributedString(string: task.title, attributes: attrs)
        titleLabel.textColor = task.isCompleted ? .tertiaryLabel : .label

        subtitleLabel.text = task.description.isEmpty ? nil : task.description
        subtitleLabel.isHidden = task.description.isEmpty

        switch task.priority {
        case .low:    priorityDot.backgroundColor = .systemGreen
        case .medium: priorityDot.backgroundColor = .systemYellow
        case .high:   priorityDot.backgroundColor = .systemRed
        }

        if let due = task.dueDate {
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            formatter.timeStyle = .none
            dueDateLabel.text = "Due: \(formatter.string(from: due))"
            dueDateLabel.textColor = task.isOverdue ? .systemRed : .secondaryLabel
            dueDateLabel.isHidden = false
        } else {
            dueDateLabel.isHidden = true
        }

        let imageName = task.isCompleted ? "checkmark.circle.fill" : "circle"
        let config = UIImage.SymbolConfiguration(pointSize: 22, weight: .regular)
        checkButton.setImage(UIImage(systemName: imageName, withConfiguration: config), for: .normal)
        checkButton.tintColor = task.isCompleted ? .systemGreen : .tertiaryLabel
    }

    @objc private func toggleTapped() {
        guard let task else { return }
        onToggle?(task)
    }
}
