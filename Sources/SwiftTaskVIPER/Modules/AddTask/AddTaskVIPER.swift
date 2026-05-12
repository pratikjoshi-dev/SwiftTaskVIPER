// AddTaskVIPER.swift
// SwiftTaskVIPER — Modules/AddTask

import UIKit

// MARK: ─── CONTRACTS ───────────────────────────────────────────────────────────

protocol AddTaskPresenterInput: AnyObject {
    func didTapSave(title: String, description: String, priority: TaskPriority, dueDate: Date?, tags: String)
    func didTapCancel()
}

protocol AddTaskViewOutput: AnyObject {
    func displayValidationError(_ message: String)
    func dismissView()
}

protocol AddTaskInteractorInput: AnyObject {
    func saveTask(title: String, description: String, priority: TaskPriority, dueDate: Date?, tags: [String])
}

protocol AddTaskInteractorOutput: AnyObject {
    func didSaveTaskSuccessfully()
    func didFailToSave(_ error: Error)
}

protocol AddTaskRouterProtocol: AnyObject {
    func dismiss()
}

// MARK: ─── ROUTER ──────────────────────────────────────────────────────────────

final class AddTaskRouter: AddTaskRouterProtocol {
    weak var viewController: UIViewController?

    static func build(onSave: @escaping (Task) -> Void) -> UIViewController {
        let interactor = AddTaskInteractor(store: TaskStore.shared, onSave: onSave)
        let router     = AddTaskRouter()
        let presenter  = AddTaskPresenter(interactor: interactor, router: router)
        interactor.output = presenter
        let vc = AddTaskViewController(presenter: presenter)
        presenter.view = vc
        router.viewController = vc
        let nav = UINavigationController(rootViewController: vc)
        return nav
    }

    func dismiss() {
        viewController?.dismiss(animated: true)
    }
}

// MARK: ─── INTERACTOR ──────────────────────────────────────────────────────────

final class AddTaskInteractor: AddTaskInteractorInput {
    weak var output: AddTaskInteractorOutput?
    private let store: TaskStoreProtocol
    private let onSave: (Task) -> Void

    init(store: TaskStoreProtocol, onSave: @escaping (Task) -> Void) {
        self.store  = store
        self.onSave = onSave
    }

    func saveTask(title: String, description: String, priority: TaskPriority, dueDate: Date?, tags: [String]) {
        let task = Task(title: title, description: description, priority: priority, dueDate: dueDate, tags: tags)
        do {
            try store.save(task)
            onSave(task)
            output?.didSaveTaskSuccessfully()
        } catch {
            output?.didFailToSave(error)
        }
    }
}

// MARK: ─── PRESENTER ───────────────────────────────────────────────────────────

final class AddTaskPresenter: AddTaskPresenterInput, AddTaskInteractorOutput {
    weak var view: AddTaskViewOutput?
    private let interactor: AddTaskInteractorInput
    private let router: AddTaskRouterProtocol

    init(interactor: AddTaskInteractorInput, router: AddTaskRouterProtocol) {
        self.interactor = interactor
        self.router     = router
    }

    func didTapSave(title: String, description: String, priority: TaskPriority, dueDate: Date?, tags: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            view?.displayValidationError("Title cannot be empty.")
            return
        }
        let tagList = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        interactor.saveTask(title: trimmed, description: description, priority: priority, dueDate: dueDate, tags: tagList)
    }

    func didTapCancel() { router.dismiss() }
    func didSaveTaskSuccessfully() { view?.dismissView() }
    func didFailToSave(_ error: Error) { view?.displayValidationError(error.localizedDescription) }
}

// MARK: ─── VIEW ────────────────────────────────────────────────────────────────

final class AddTaskViewController: UIViewController, AddTaskViewOutput {
    private let presenter: AddTaskPresenterInput

    private let titleField: UITextField = {
        let f = UITextField()
        f.placeholder = "Task title *"
        f.borderStyle = .roundedRect
        f.font = .systemFont(ofSize: 16)
        return f
    }()

    private let descriptionView: UITextView = {
        let t = UITextView()
        t.font = .systemFont(ofSize: 15)
        t.layer.cornerRadius = 8
        t.layer.borderColor = UIColor.systemGray4.cgColor
        t.layer.borderWidth = 1
        t.textContainerInset = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        return t
    }()

    private let priorityControl: UISegmentedControl = {
        let sc = UISegmentedControl(items: TaskPriority.allCases.map { "\($0.emoji) \($0.title)" })
        sc.selectedSegmentIndex = 1
        return sc
    }()

    private let dueDatePicker: UIDatePicker = {
        let dp = UIDatePicker()
        dp.datePickerMode = .date
        dp.preferredDatePickerStyle = .compact
        dp.minimumDate = Date()
        return dp
    }()

    private let dueDateSwitch = UISwitch()

    private let tagsField: UITextField = {
        let f = UITextField()
        f.placeholder = "Tags (comma-separated)"
        f.borderStyle = .roundedRect
        f.font = .systemFont(ofSize: 15)
        return f
    }()

    init(presenter: AddTaskPresenterInput) {
        self.presenter = presenter
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Add Task"
        view.backgroundColor = .systemGroupedBackground

        navigationItem.leftBarButtonItem  = UIBarButtonItem(barButtonSystemItem: .cancel, target: self, action: #selector(cancelTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .save,   target: self, action: #selector(saveTapped))

        setupLayout()
        dueDateSwitch.addTarget(self, action: #selector(dueDateToggled), for: .valueChanged)
        dueDatePicker.isHidden = true
    }

    private func setupLayout() {
        let dueDateRow = UIStackView(arrangedSubviews: [
            labelFor("Due Date"), UIView(), dueDateSwitch, dueDatePicker
        ])
        dueDateRow.axis    = .horizontal
        dueDateRow.spacing = 8
        dueDateRow.alignment = .center

        let stack = UIStackView(arrangedSubviews: [
            labelFor("Title"),         titleField,
            labelFor("Description"),   descriptionView,
            labelFor("Priority"),      priorityControl,
            dueDateRow,
            labelFor("Tags"),          tagsField
        ])
        stack.axis    = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)
        view.addSubview(scroll)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),

            stack.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -20),
            stack.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: scroll.trailingAnchor, constant: -16),
            stack.widthAnchor.constraint(equalTo: scroll.widthAnchor, constant: -32),

            descriptionView.heightAnchor.constraint(equalToConstant: 100)
        ])
    }

    private func labelFor(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.font = .systemFont(ofSize: 13, weight: .semibold)
        l.textColor = .secondaryLabel
        return l
    }

    @objc private func saveTapped() {
        let priority = TaskPriority.allCases[priorityControl.selectedSegmentIndex]
        presenter.didTapSave(
            title:       titleField.text ?? "",
            description: descriptionView.text ?? "",
            priority:    priority,
            dueDate:     dueDateSwitch.isOn ? dueDatePicker.date : nil,
            tags:        tagsField.text ?? ""
        )
    }

    @objc private func cancelTapped() { presenter.didTapCancel() }

    @objc private func dueDateToggled() {
        dueDatePicker.isHidden = !dueDateSwitch.isOn
    }

    // MARK: AddTaskViewOutput

    func displayValidationError(_ message: String) {
        let alert = UIAlertController(title: "Oops", message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    func dismissView() {
        dismiss(animated: true)
    }
}
