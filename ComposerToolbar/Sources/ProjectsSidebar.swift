import UIKit
import WebKit
import ObjectiveC.runtime

private final class SidebarListCell: UICollectionViewListCell {
    var shimmerTitle = false {
        didSet { setNeedsLayout() }
    }

    private let shimmer = CAGradientLayer()
    private weak var shimmeringLabel: UILabel?

    override func layoutSubviews() {
        super.layoutSubviews()
        let title = (contentConfiguration as? UIListContentConfiguration)?.text
        let label = shimmerTitle && !UIAccessibility.isReduceMotionEnabled
            ? title.flatMap { titleLabel(in: contentView, text: $0) } : nil
        if shimmeringLabel !== label {
            shimmeringLabel?.layer.mask = nil
            shimmeringLabel = label
        }
        guard let label, !label.bounds.isEmpty else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let width = label.bounds.width
        let span = DSHShimmer.sweepTravel + DSHShimmer.stops[3]
        shimmer.frame = CGRect(x: label.bounds.minX + width * DSHShimmer.sweepStart, y: label.bounds.minY,
                               width: width * span, height: label.bounds.height)
        CATransaction.commit()
        guard label.layer.mask !== shimmer else { return }

        let base = UIColor.white.withAlphaComponent(0.55).cgColor
        let highlight = UIColor.white.cgColor
        shimmer.colors = [base, highlight, highlight, base]
        shimmer.startPoint = CGPoint(x: 0, y: 0.5)
        shimmer.endPoint = CGPoint(x: 1, y: 0.5)
        let locations = (0...DSHShimmer.sweepSteps).map { step in
            DSHShimmer.stops.map { stop in
                NSNumber(value: (DSHShimmer.leading(at: step) - DSHShimmer.sweepStart + stop) / span)
            }
        }
        shimmer.locations = locations.last
        label.layer.mask = shimmer

        let sweep = CAKeyframeAnimation(keyPath: "locations")
        sweep.values = locations + [locations[DSHShimmer.sweepSteps]]
        sweep.keyTimes = (0...DSHShimmer.sweepSteps).map { step in
            NSNumber(value: Double(step) / Double(DSHShimmer.sweepSteps) *
                     DSHShimmer.sweepDuration / DSHShimmer.repeatInterval)
        } + [1]
        sweep.calculationMode = .discrete
        sweep.beginTime = shimmer.convertTime(CACurrentMediaTime(), from: nil) + DSHShimmer.startDelay
        sweep.duration = DSHShimmer.repeatInterval
        sweep.repeatCount = .infinity
        shimmer.add(sweep, forKey: "titleShimmer")
    }

    private func titleLabel(in view: UIView, text: String) -> UILabel? {
        if let label = view as? UILabel, label.text == text { return label }
        for child in view.subviews {
            if let label = titleLabel(in: child, text: text) { return label }
        }
        return nil
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        shimmeringLabel?.layer.mask = nil
        shimmeringLabel = nil
    }
}

final class ProjectsSidebar: UICollectionViewController {
    weak var drawer: ProjectsDrawer?
    private struct Project: Codable {
        var id = UUID()
        var name: String
        var threads: [Thread]
        var expanded = true
        var remoteID: String?
    }

    private struct Thread: Codable {
        var id = UUID()
        var name: String
        var pinned = false
        var unread = false
        var archived = false
        var remoteID: String?
        var running: Bool?
        var workingDirectory: String?
    }

    private static let storageKey = "dsh.placeholder.projects"
    private var projects: [Project] = []
    private var showsArchived = false
    private var remote: DSHRemote?
    private var loginTask: Task<Void, Never>?
    private var creatingChat = false
    private var statusTask: Task<Void, Never>?
    private var openedThread: UUID?
    private var lastOpenedProjectID: UUID?
    private weak var openedComposer: ComposerRootController?
    private var remoteDrafts: [String: String] = [:]
    private func threads(in project: Project) -> [Thread] {
        let visible = project.threads.filter { showsArchived || !$0.archived }
        return visible.filter(\.pinned) + visible.filter { !$0.pinned }
    }

    private static let collapsedThreadLimit = 5
    private var expandedProjects: Set<UUID> = []

    private enum Item: Hashable {
        case project(UUID)
        case thread(projectID: UUID, threadID: UUID)
        case toggleMore(projectID: UUID)
    }

    private var dataSource: UICollectionViewDiffableDataSource<UUID, Item>!

    init() {
        var configuration = UICollectionLayoutListConfiguration(appearance: .sidebar)
        configuration.headerMode = .firstItemInSection
        configuration.backgroundColor = .clear
        super.init(collectionViewLayout: UICollectionViewCompositionalLayout.list(using: configuration))
    }

    required init?(coder: NSCoder) { nil }

    static func makeRoot() -> UIViewController { ProjectsDrawer() }

    override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.title = "Projects"
        collectionView.backgroundColor = .clear
        let newChat = UIBarButtonItem(primaryAction: action("New Chat", "plus") { $0.newChat() })
        newChat.style = .prominent
        newChat.tintColor = .label
        toolbarItems = [UIBarButtonItem(systemItem: .flexibleSpace), newChat]
        navigationController?.setToolbarHidden(false, animated: false)
        collectionView.topEdgeEffect.style = .soft
        collectionView.bottomEdgeEffect.isHidden = true
        navigationItem.largeTitleDisplayMode = .inline
        navigationItem.titleAlignment = .leading
        navigationItem.rightBarButtonItems = [
            UIBarButtonItem(systemItem: .add, primaryAction: action("Add Project", "plus") { sidebar in
                sidebar.editTitle("Add Project") { name in
                    sidebar.projects.append(Project(name: name, threads: []))
                    sidebar.refresh()
                }
            }),
            UIBarButtonItem(image: UIImage(systemName: "archivebox"), primaryAction:
                action("Show Archived Threads", "archivebox") { sidebar in
                    sidebar.showsArchived.toggle()
                    sidebar.updateArchiveButton()
                    sidebar.applyProjects()
                })
        ]
        if !ProcessInfo.processInfo.arguments.contains("--sidebar-fixture") {
            navigationItem.leftBarButtonItem = UIBarButtonItem(
                image: UIImage(systemName: "link"),
                primaryAction: action("Connect to DSH", "link") { $0.connectPrompt() }
            )
            let refresh = UIRefreshControl()
            refresh.addAction(UIAction { [weak self] _ in self?.reloadRemote() }, for: .valueChanged)
            collectionView.refreshControl = refresh
        }
        updateArchiveButton()
        configureList()
        let fixture = ProcessInfo.processInfo.arguments.contains("--sidebar-fixture")
        let launchURL = ProcessInfo.processInfo.environment["DSH_LOGIN_URL"].flatMap(URL.init(string:))
        if !fixture, let url = launchURL ?? DSHRemote.savedLoginURL {
            projects = []
            connect(to: url, remember: launchURL != nil)
        }
        applyProjects()
    }

    private func updateArchiveButton() {
        let button = navigationItem.rightBarButtonItems?.last
        button?.accessibilityIdentifier = "sidebar-archive"
        button?.accessibilityLabel = showsArchived ? "Hide Archived Threads" : "Show Archived Threads"
        button?.isSelected = showsArchived
    }

    private func configureList() {
        let registration = UICollectionView.CellRegistration<SidebarListCell, Item> { [weak self] cell, _, item in
            guard let self else { return }
            cell.shimmerTitle = false
            switch item {
            case .project(let id):
                let project = self.projects.first { $0.id == id }
                var content = UIListContentConfiguration.sidebarHeader()
                content.text = project?.name
                cell.contentConfiguration = content
                cell.accessibilityIdentifier = project.map { "project-\($0.name)" }
                cell.accessories = [.outlineDisclosure(options: .init(style: .header))]
            case .thread(let projectID, let threadID):
                let thread = self.projects.first { $0.id == projectID }?.threads.first { $0.id == threadID }
                var content = UIListContentConfiguration.sidebarCell()
                content.text = thread?.name
                if let thread {
                    if thread.archived { content.secondaryText = "Archived" }
                    else if thread.unread { content.secondaryText = "Unread" }
                }
                cell.accessibilityIdentifier = thread.map { "thread-\($0.name)" }
                cell.contentConfiguration = content
                cell.shimmerTitle = thread?.running == true && thread?.archived == false
                cell.accessories = []
            case .toggleMore(let projectID):
                var content = UIListContentConfiguration.sidebarCell()
                let expanded = self.expandedProjects.contains(projectID)
                content.text = expanded ? "Show less" : "Show more"
                content.textProperties.color = .secondaryLabel
                content.textProperties.font = .preferredFont(forTextStyle: .subheadline)
                cell.contentConfiguration = content
                cell.accessibilityIdentifier = "toggle-more-\(projectID.uuidString)"
                cell.accessories = []
            }
        }
        dataSource = UICollectionViewDiffableDataSource(collectionView: collectionView) { collectionView, indexPath, item in
            collectionView.dequeueConfiguredReusableCell(using: registration, for: indexPath, item: item)
        }
        dataSource.sectionSnapshotHandlers.willExpandItem = { [weak self] item in self?.setExpanded(true, for: item) }
        dataSource.sectionSnapshotHandlers.willCollapseItem = { [weak self] item in self?.setExpanded(false, for: item) }
    }

    private func setExpanded(_ expanded: Bool, for item: Item) {
        guard case .project(let id) = item, let index = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[index].expanded = expanded
        saveProjects()
    }

    private func applyProjects(animated: Bool = false) {
        let previous = dataSource.snapshot()
        var sections = previous
        sections.deleteSections(previous.sectionIdentifiers.filter { id in !projects.contains { $0.id == id } })
        sections.appendSections(projects.map(\.id).filter { !previous.sectionIdentifiers.contains($0) })
        sections.reconfigureItems(sections.itemIdentifiers)
        dataSource.apply(sections, animatingDifferences: animated)
        for project in projects {
            var snapshot = NSDiffableDataSourceSectionSnapshot<Item>()
            let header = Item.project(project.id)
            snapshot.append([header])
            let allThreads = threads(in: project)
            let showAll = expandedProjects.contains(project.id)
            let visibleThreads = showAll || allThreads.count <= Self.collapsedThreadLimit
                ? allThreads : Array(allThreads.prefix(Self.collapsedThreadLimit))
            var childItems = visibleThreads.map { Item.thread(projectID: project.id, threadID: $0.id) }
            if allThreads.count > Self.collapsedThreadLimit {
                childItems.append(.toggleMore(projectID: project.id))
            }
            snapshot.append(childItems, to: header)
            if project.expanded { snapshot.expand([header]) }
            dataSource.apply(snapshot, to: project.id, animatingDifferences: animated)
            if let openedThread,
               let indexPath = dataSource.indexPath(for: .thread(projectID: project.id, threadID: openedThread)) {
                collectionView.selectItem(at: indexPath, animated: false, scrollPosition: [])
            }
        }
    }

    override func collectionView(_ collectionView: UICollectionView, shouldSelectItemAt indexPath: IndexPath) -> Bool {
        guard let item = dataSource.itemIdentifier(for: indexPath) else { return false }
        guard case .thread(let projectID, let threadID) = item else { return true }
        return projects.first(where: { $0.id == projectID })?.threads.first(where: { $0.id == threadID })?.archived == false
    }

    override func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        if case .toggleMore(let projectID) = dataSource.itemIdentifier(for: indexPath) {
            collectionView.deselectItem(at: indexPath, animated: true)
            if expandedProjects.contains(projectID) {
                expandedProjects.remove(projectID)
            } else {
                expandedProjects.insert(projectID)
            }
            applyProjects(animated: true)
            return
        }
        if case .project(let id) = dataSource.itemIdentifier(for: indexPath) {
            collectionView.deselectItem(at: indexPath, animated: false)
            let item = Item.project(id)
            var snapshot = dataSource.snapshot(for: id)
            let expanded = !snapshot.isExpanded(item)
            if expanded { snapshot.expand([item]) } else { snapshot.collapse([item]) }
            setExpanded(expanded, for: item)
            dataSource.apply(snapshot, to: id, animatingDifferences: false)
            for project in projects {
                if let openedThread,
                   let indexPath = dataSource.indexPath(for: .thread(projectID: project.id, threadID: openedThread)) {
                    collectionView.selectItem(at: indexPath, animated: false, scrollPosition: [])
                    break
                }
            }
            return
        }
        guard case .thread(let projectID, let threadID) = dataSource.itemIdentifier(for: indexPath),
              let thread = projects.first(where: { $0.id == projectID })?.threads.first(where: { $0.id == threadID }),
              !thread.archived else { return }
        open(thread, in: projectID)
    }

    override func collectionView(_ collectionView: UICollectionView,
                                 contextMenuConfigurationForItemsAt indexPaths: [IndexPath],
                                 point: CGPoint) -> UIContextMenuConfiguration? {
        guard let indexPath = indexPaths.first, let item = dataSource.itemIdentifier(for: indexPath) else { return nil }
        switch item {
        case .project(let projectID): return contextMenu(projectID: projectID, threadID: nil)
        case .thread(let projectID, let threadID): return contextMenu(projectID: projectID, threadID: threadID)
        case .toggleMore: return nil
        }
    }

    override func collectionView(_ collectionView: UICollectionView,
                                 willDisplayContextMenu configuration: UIContextMenuConfiguration,
                                 animator: (any UIContextMenuInteractionAnimating)?) {
        drawer?.setContextMenuVisible(true)
    }

    override func collectionView(_ collectionView: UICollectionView,
                                 willEndContextMenuInteraction configuration: UIContextMenuConfiguration,
                                 animator: (any UIContextMenuInteractionAnimating)?) {
        if let animator {
            animator.addCompletion { [weak self] in self?.drawer?.setContextMenuVisible(false) }
        } else {
            drawer?.setContextMenuVisible(false)
        }
    }

    private func contextMenu(projectID: UUID, threadID: UUID?) -> UIContextMenuConfiguration {
        UIContextMenuConfiguration(identifier: nil, previewProvider: nil) { [weak self] _ in
            self?.menu(projectID: projectID, threadID: threadID)
        }
    }

    private func menu(projectID: UUID, threadID: UUID?) -> UIMenu? {
        guard let project = projects.first(where: { $0.id == projectID }) else { return nil }
        if let remote {
            if threadID == nil {
                var actions = [action("New Chat", "square.and.pencil") { $0.newChat(in: projectID) }]
                if let id = project.remoteID {
                    actions.append(action("Rename", "pencil") { sidebar in
                        sidebar.editTitle("Rename Project", current: project.name) { title in
                            sidebar.changeWorkspace(using: remote, method: "rename", id: id, title: title)
                        }
                    })
                    actions.append(action("Archive All Threads", "archivebox", attributes: project.threads.allSatisfy(\.archived) ? .disabled : []) { sidebar in
                        sidebar.changeWorkspace(using: remote, method: "archiveAllSessions", id: id)
                    })
                    actions.append(action("Remove Project", "trash", attributes: .destructive) { $0.remove(project) })
                }
                return UIMenu(children: actions)
            }
            guard let thread = project.threads.first(where: { $0.id == threadID }), let id = thread.remoteID else { return nil }
            return UIMenu(children: [action("Copy Session ID", "doc.on.doc") { _ in UIPasteboard.general.string = id }])
        }
        guard let threadID else {
            return UIMenu(children: [
                action("New Thread", "square.and.pencil") { $0.addThread(Thread(name: "New Thread"), to: projectID) },
                action("Rename", "pencil") { sidebar in
                    sidebar.editTitle("Rename Project", current: project.name) { name in
                        guard let index = sidebar.projects.firstIndex(where: { $0.id == projectID }) else { return }
                        sidebar.projects[index].name = name
                        sidebar.refresh()
                    }
                },
                action("Archive All Threads", "archivebox", attributes: project.threads.allSatisfy(\.archived) ? .disabled : []) { sidebar in
                    guard let index = sidebar.projects.firstIndex(where: { $0.id == projectID }) else { return }
                    for threadIndex in sidebar.projects[index].threads.indices {
                        sidebar.projects[index].threads[threadIndex].archived = true
                        sidebar.projects[index].threads[threadIndex].pinned = false
                    }
                    sidebar.refresh()
                },
                action("Remove Project", "trash", attributes: .destructive) { sidebar in
                    sidebar.remove(project)
                }
            ])
        }
        guard let thread = project.threads.first(where: { $0.id == threadID }) else { return nil }
        var actions: [UIMenuElement] = []
        if !thread.archived {
            actions.append(action(thread.pinned ? "Unpin" : "Pin", thread.pinned ? "pin.slash" : "pin") { sidebar in
                sidebar.update(threadID, in: projectID) { $0.pinned.toggle() }
            })
            actions.append(action(thread.unread ? "Mark as Read" : "Mark as Unread", "envelope") { sidebar in
                sidebar.update(threadID, in: projectID) { $0.unread.toggle() }
            })
        }
        actions += [
            action("Rename", "pencil") { sidebar in
                sidebar.editTitle("Rename Thread", current: thread.name) { name in
                    sidebar.update(threadID, in: projectID) { $0.name = name }
                }
            },
            action("Fork", "arrow.branch") { $0.fork(thread, in: projectID) },
            action("Copy Session ID", "doc.on.doc") { _ in UIPasteboard.general.string = threadID.uuidString },
            action(thread.archived ? "Restore" : "Archive", "archivebox") { sidebar in
                sidebar.update(threadID, in: projectID) {
                    $0.archived.toggle()
                    $0.pinned = false
                }
            }
        ]
        return UIMenu(children: actions)
    }

    private func action(_ title: String, _ icon: String, attributes: UIMenuElement.Attributes = [],
                        perform: @escaping (ProjectsSidebar) -> Void) -> UIAction {
        UIAction(title: title, image: UIImage(systemName: icon), attributes: attributes) { [weak self] _ in
            if let self { perform(self) }
        }
    }

    private func open(_ thread: Thread, in projectID: UUID) {
        rememberRemoteDraft()
        openedThread = thread.id
        lastOpenedProjectID = projectID
        update(thread.id, in: projectID) { $0.unread = false }
        let composer = ComposerRootController()
        openedComposer = composer
        composer.title = thread.name
        composer.navigationItem.largeTitleDisplayMode = .inline
        composer.navigationItem.titleAlignment = .leading
        if let id = thread.remoteID, let remote {
            composer.remoteThread = DSHTurns(sessionID: id, remote: remote, workingDirectory: thread.workingDirectory) { [weak self] sequence in
                try await self?.forkRemote(thread, in: projectID, at: sequence)
            }
        } else {
            composer.conversation.fileURL = conversationURL(thread.id)
        }
        if thread.name == "New Chat" {
            let projectName = projects.first(where: { $0.id == projectID })?.name ?? defaultWorkspaceName()
            let picker = makeWorkspacePickerButton(title: projectName, selected: projectID) { [weak self] selectedID in
                guard let self, selectedID != projectID else { return }
                self.newChat(in: selectedID)
            }
            picker.translatesAutoresizingMaskIntoConstraints = false
            composer.view.addSubview(picker)
            NSLayoutConstraint.activate([
                picker.centerXAnchor.constraint(equalTo: composer.view.centerXAnchor),
                picker.centerYAnchor.constraint(equalTo: composer.view.centerYAnchor, constant: -40)
            ])
        }
        drawer?.show(composer)
        if let id = thread.remoteID, let draft = remoteDrafts.removeValue(forKey: id) {
            composer.draftText = draft
        }
    }

    private func rememberRemoteDraft() {
        guard let composer = openedComposer, let id = composer.remoteThread?.sessionID else { return }
        let text = composer.draftText
        remoteDrafts[id] = text.isEmpty ? nil : text
    }

    func workspacePickerMenu(selected projectID: UUID?, onSelect: @escaping (UUID) -> Void) -> UIMenu {
        UIMenu(title: "Project", children: [
            UIDeferredMenuElement.uncached { [weak self] completion in
                guard let self else { completion([]); return }
                let actions = self.projects.map { project in
                    UIAction(
                        title: project.name,
                        image: UIImage(systemName: "folder"),
                        state: project.id == projectID ? .on : .off
                    ) { _ in
                        onSelect(project.id)
                    }
                }
                completion(actions)
            }
        ])
    }

    func makeWorkspacePickerButton(title: String, selected projectID: UUID?, onSelect: @escaping (UUID) -> Void) -> UIButton {
        var config = UIButton.Configuration.tinted()
        config.baseBackgroundColor = .secondarySystemFill
        config.baseForegroundColor = .label
        config.cornerStyle = .capsule
        config.image = UIImage(systemName: "chevron.up.chevron.down", withConfiguration: UIImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
        config.imagePlacement = .trailing
        config.imagePadding = 6
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        config.title = title
        let button = UIButton(configuration: config)
        button.menu = workspacePickerMenu(selected: projectID, onSelect: onSelect)
        button.showsMenuAsPrimaryAction = true
        button.accessibilityIdentifier = "workspace-picker"
        return button
    }

    func defaultWorkspaceID() -> UUID? {
        if let lastOpenedProjectID, projects.contains(where: { $0.id == lastOpenedProjectID }) {
            return lastOpenedProjectID
        }
        return projects.first(where: { $0.threads.contains { $0.id == openedThread } })?.id ?? projects.first?.id
    }

    func workspaceName(for id: UUID) -> String? {
        projects.first(where: { $0.id == id })?.name
    }

    func defaultWorkspaceName() -> String {
        guard let id = defaultWorkspaceID(), let project = projects.first(where: { $0.id == id }) else {
            return "default-workspace"
        }
        return project.name
    }

    func startNewChatAndSend(in projectID: UUID?, text: String, attachments: [DSHRemote.UploadAttachment]) {
        guard !creatingChat else { return }
        guard let remote else { connectPrompt(); return }
        let targetProject = projects.first(where: { $0.id == projectID }) ?? projects.first
        creatingChat = true
        Task {
            defer { creatingChat = false }
            do {
                let id = try await remote.createSession(workspaceID: targetProject?.remoteID)
                guard self.remote === remote else { return }
                let thread = Thread(name: "New Chat", remoteID: id)
                if let pid = targetProject?.id {
                    addThread(thread, to: pid)
                }
                let requestID = UUID().uuidString
                try await remote.prompt(text, attachments: attachments, sessionID: id, requestID: requestID)
                openedComposer?.remoteThread?.showAcceptedPrompt(text, attachments: attachments, requestID: requestID, from: .zero)
            } catch {
                drawer?.showError("Couldn’t Send Prompt", message: error.localizedDescription)
            }
        }
    }

    func startNewChat(in projectID: UUID) {
        newChat(in: projectID)
    }

    private func newChat() {
        guard !creatingChat else { return }
        guard remote != nil else { connectPrompt(); return }
        if projects.isEmpty { projects.append(Project(name: "Ungrouped", threads: [])) }
        guard let projectID = defaultWorkspaceID() else { return }
        newChat(in: projectID)
    }

    private func newChat(in projectID: UUID) {
        guard projects.contains(where: { $0.id == projectID }) else { return }
        guard remote != nil else {
            connectPrompt()
            return
        }
        lastOpenedProjectID = projectID
        openedThread = nil
        drawer?.clearThread(preselectedProjectID: projectID)
        drawer?.setOpen(false)
    }

    private func conversationURL(_ id: UUID) -> URL {
        URL.applicationSupportDirectory.appending(path: "conversation-\(id.uuidString).json")
    }

    private func addThread(_ thread: Thread, to projectID: UUID) {
        guard let index = projects.firstIndex(where: { $0.id == projectID }) else { return }
        projects[index].expanded = true
        projects[index].threads.insert(thread, at: 0)
        open(thread, in: projectID)
    }

    private func fork(_ source: Thread, in projectID: UUID) {
        if source.remoteID != nil {
            Task {
                do {
                    try await forkRemote(source, in: projectID, at: nil)
                } catch {
                    drawer?.showError("Couldn’t Branch Chat", message: error.localizedDescription)
                }
            }
            return
        }
        let thread = Thread(name: "Fork of \(source.name)")
        do {
            try FileManager.default.copyItem(at: conversationURL(source.id), to: conversationURL(thread.id))
        } catch CocoaError.fileNoSuchFile {
            // Empty threads have no transcript file yet.
        } catch {
            let alert = UIAlertController(title: "Couldn’t Fork Thread", message: error.localizedDescription, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            present(alert, animated: true)
            return
        }
        addThread(thread, to: projectID)
    }

    private func forkRemote(_ source: Thread, in projectID: UUID, at sequence: Int?) async throws {
        guard let remote, let sourceID = source.remoteID else { return }
        let id = try await remote.forkSession(sourceID, at: sequence)
        guard self.remote === remote else { return }
        addThread(Thread(name: "Fork of \(source.name)", remoteID: id), to: projectID)
    }

    private func update(_ id: UUID, in projectID: UUID, change: (inout Thread) -> Void) {
        guard let project = projects.firstIndex(where: { $0.id == projectID }),
              let thread = projects[project].threads.firstIndex(where: { $0.id == id }) else { return }
        change(&projects[project].threads[thread])
        refresh()
    }

    private func refresh() {
        if let id = openedThread {
            if let thread = projects.lazy.flatMap(\.threads).first(where: { $0.id == id && !$0.archived }) {
                openedComposer?.title = thread.name
            } else {
                openedThread = nil
                openedComposer = nil
                drawer?.clearThread()
            }
        }
        saveProjects()
        applyProjects()
    }

    private func saveProjects() {
        if remote == nil, !ProcessInfo.processInfo.arguments.contains("--sidebar-fixture"),
           let data = try? JSONEncoder().encode(projects) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func connectPrompt() {
        let alert = UIAlertController(title: "Connect to DSH", message: "Paste a DSH Web login link or an owner-issued Liveshare link.", preferredStyle: .alert)
        alert.addTextField {
            $0.placeholder = "DSH login link"
            $0.isSecureTextEntry = true
            $0.keyboardType = .URL
            $0.autocapitalizationType = .none
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Connect", style: .default) { [weak self, weak alert] _ in
            guard let text = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let url = URL(string: text) else { return }
            self?.connect(to: url)
        })
        alert.addAction(UIAlertAction(title: "Sign In to Liveshare", style: .default) { [weak self, weak alert] _ in
            guard let text = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  let url = URL(string: text) else { return }
            self?.signInToLiveshare(at: url)
        })
        present(alert, animated: true)
    }

    private func signInToLiveshare(at url: URL) {
        guard let connection = try? DSHRemote(loginURL: url) else {
            drawer?.showError("Couldn’t Open Liveshare", message: "Use an HTTPS Liveshare link.")
            return
        }
        let browser = DSHLiveshareSignIn(url: url, connection: connection) { [weak self] connection in
            guard let self else { return }
            loginTask?.cancel()
            loginTask = Task {
                do {
                    try await self.loadProjects(from: connection)
                } catch {
                    guard !Task.isCancelled else { return }
                    self.drawer?.showError("Couldn’t Connect to DSH", message: error.localizedDescription)
                }
            }
        }
        present(UINavigationController(rootViewController: browser), animated: true)
    }

    private func connect(to url: URL, remember: Bool = true) {
        loginTask?.cancel()
        loginTask = Task { [weak self] in
            guard let self else { return }
            do {
                let connection = try DSHRemote(loginURL: url)
                try await connection.signIn(at: url)
                try await loadProjects(from: connection)
                if remember && !DSHRemote.saveLoginURL(url) {
                    drawer?.showError("Connected to DSH", message: "The login link couldn’t be saved for relaunch.")
                }
            } catch {
                guard !Task.isCancelled else { return }
                drawer?.showError("Couldn’t Connect to DSH", message: error.localizedDescription)
            }
        }
    }

    private func reloadRemote() {
        guard let remote else {
            collectionView.refreshControl?.endRefreshing()
            return
        }
        loginTask?.cancel()
        loginTask = Task { [weak self] in
            guard let self else { return }
            defer { collectionView.refreshControl?.endRefreshing() }
            do {
                try await loadProjects(from: remote)
            } catch {
                guard !Task.isCancelled else { return }
                drawer?.showError("Couldn’t Refresh Projects", message: error.localizedDescription)
            }
        }
    }

    func setStatusUpdatesVisible(_ visible: Bool) {
        statusTask?.cancel()
        guard visible, let remote else { return }
        statusTask = Task { [weak self] in
            while !Task.isCancelled {
                if let summary = try? await remote.sessions(), !Task.isCancelled {
                    guard let self else { return }
                    let known = Set(projects.flatMap(\.threads).compactMap(\.remoteID))
                    if summary.items.contains(where: { $0.running && $0.parentSessionId == nil && !known.contains($0.sessionId) }) {
                        try? await loadProjects(from: remote)
                    } else {
                        updateRunningStatus(summary.items)
                    }
                }
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }

    private func updateRunningStatus(_ sessions: [DSHRemote.Session]) {
        let running = Dictionary(sessions.map { ($0.sessionId, $0.running) }, uniquingKeysWith: { first, _ in first })
        for projectIndex in projects.indices {
            let projectID = projects[projectIndex].id
            for threadIndex in projects[projectIndex].threads.indices {
                let thread = projects[projectIndex].threads[threadIndex]
                guard let id = thread.remoteID, let active = running[id], thread.running != active else { continue }
                projects[projectIndex].threads[threadIndex].running = active
                let item = Item.thread(projectID: projectID, threadID: thread.id)
                if let indexPath = dataSource.indexPath(for: item),
                   let cell = collectionView.cellForItem(at: indexPath) as? SidebarListCell {
                    cell.shimmerTitle = active && !thread.archived
                }
            }
        }
    }

    private func loadProjects(from connection: DSHRemote) async throws {
        let (sessions, workspaces) = try await connection.projects()
        try Task.checkCancellation()
        let archived = Set(workspaces.archivedSessionIds)
        let pinned = Set(workspaces.pinnedSessionIds)
        let isSwitchingHost = remote !== connection
        let previousSessionID = isSwitchingHost ? openedComposer?.remoteThread?.sessionID : nil
        let sharedSessionID = isSwitchingHost ? connection.liveshareSessionID : nil
        let previousProjects = isSwitchingHost ? [] : projects
        let previousIDs = Dictionary(previousProjects.flatMap(\.threads).compactMap { thread in
            thread.remoteID.map { ($0, thread.id) }
        }, uniquingKeysWith: { first, _ in first })
        let eligible = sessions.items.filter { session in
            session.sessionId == sharedSessionID ||
                (session.parentSessionId == nil && (!session.blank || session.running ||
                 previousIDs[session.sessionId] != nil || session.sessionId == previousSessionID))
        }
        let byID = Dictionary(eligible.map { ($0.sessionId, $0) }, uniquingKeysWith: { first, _ in first })
        func thread(_ session: DSHRemote.Session) -> Thread {
            Thread(id: previousIDs[session.sessionId] ?? UUID(), name: session.blank ? "New Chat" : session.displayTitle,
                   pinned: pinned.contains(session.sessionId), archived: archived.contains(session.sessionId),
                   remoteID: session.sessionId, running: session.running, workingDirectory: session.cwd)
        }
        var included = Set<String>()
        var next = workspaces.items.map { workspace in
            let threads = workspace.sessionIds.filter { included.insert($0).inserted }.compactMap { byID[$0] }.map(thread)
            let previous = previousProjects.first { $0.remoteID == workspace.workspaceId }
            return Project(id: previous?.id ?? UUID(), name: workspace.title, threads: threads,
                           expanded: previous?.expanded ?? true, remoteID: workspace.workspaceId)
        }
        let ungrouped = eligible.filter { !included.contains($0.sessionId) }.sorted { $0.updatedAt > $1.updatedAt }
        if !ungrouped.isEmpty {
            let previous = previousProjects.first { $0.remoteID == nil }
            next.append(Project(id: previous?.id ?? UUID(), name: "Ungrouped",
                                threads: ungrouped.map(thread), expanded: previous?.expanded ?? true))
        }
        if isSwitchingHost {
            rememberRemoteDraft()
            openedThread = nil
            openedComposer = nil
            drawer?.clearThread()
            remote = connection
            setStatusUpdatesVisible(drawer?.isSidebarOpen == true)
        }
        navigationItem.rightBarButtonItems?.removeAll { $0.accessibilityIdentifier != "sidebar-archive" }
        projects = next
        refresh()
        let destinationID = sharedSessionID ?? previousSessionID.flatMap { byID[$0]?.sessionId }
        if let destinationID,
           let project = projects.first(where: { $0.threads.contains { $0.remoteID == destinationID } }),
           let thread = project.threads.first(where: { $0.remoteID == destinationID }) {
            open(thread, in: project.id)
        }
        NSLog("DSH sidebar loaded %d projects and %d threads", projects.count, projects.reduce(0) { $0 + $1.threads.count })
    }

    private func editTitle(_ title: String, current: String? = nil, save: @escaping (String) -> Void) {
        let alert = UIAlertController(title: title, message: nil, preferredStyle: .alert)
        alert.addTextField { $0.text = current; $0.placeholder = "Name" }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak alert] _ in
            guard let name = alert?.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else { return }
            save(name)
        })
        present(alert, animated: true)
    }

    private func changeWorkspace(using remote: DSHRemote, method: String, id: String, title: String? = nil) {
        Task {
            do {
                try await remote.changeWorkspace(method: method, id: id, title: title)
                guard self.remote === remote else { return }
                try await loadProjects(from: remote)
            } catch {
                drawer?.showError("Couldn’t Update Project", message: error.localizedDescription)
            }
        }
    }

    private func remove(_ project: Project) {
        let alert = UIAlertController(title: "Remove \(project.name)?", message: "Files on disk are kept.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Remove Project", style: .destructive) { [weak self] _ in
            guard let self else { return }
            if let remote, let id = project.remoteID {
                changeWorkspace(using: remote, method: "delete", id: id)
            } else {
                projects.removeAll { $0.id == project.id }
                refresh()
            }
        })
        present(alert, animated: true)
    }
}

// UIKit supplies the navigation bars and list. The container only owns the drawer movement.
final class ProjectsDrawer: UIViewController, UIGestureRecognizerDelegate {
    private static let widthFraction: CGFloat = 0.8
    private let sidebar = ProjectsSidebar()
    private let sidebarSurface = UIView()
    private let detail = UINavigationController()
    private let detailShade = UIView()
    private let dismissButton = UIButton(type: .custom)
    private var isOpen = true
    var isSidebarOpen: Bool { isOpen }
    private var sidebarWidthConstraint: NSLayoutConstraint!
    private var lastLayoutSize: CGSize = .zero
    private var displayRadius: CGFloat?
    private var progress: CGFloat = 1
    private var dragStart: CGFloat = 0
    private var settling: UIViewPropertyAnimator?
    private var sidebarWidth: CGFloat {
        min(view.bounds.width, view.bounds.height) * Self.widthFraction
    }
    private var direction: CGFloat { view.effectiveUserInterfaceLayoutDirection == .rightToLeft ? -1 : 1 }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        view.clipsToBounds = true
        sidebar.drawer = self
        let projects = UINavigationController(rootViewController: sidebar)
        sidebarSurface.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(sidebarSurface)
        for controller in [projects, detail] {
            addChild(controller)
            controller.view.translatesAutoresizingMaskIntoConstraints = false
            (controller === projects ? sidebarSurface : view).addSubview(controller.view)
            controller.didMove(toParent: self)
        }
        sidebarWidthConstraint = sidebarSurface.widthAnchor.constraint(equalToConstant: sidebarWidth)
        NSLayoutConstraint.activate([
            sidebarSurface.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sidebarWidthConstraint,
            sidebarSurface.topAnchor.constraint(equalTo: view.topAnchor),
            sidebarSurface.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            projects.view.leadingAnchor.constraint(equalTo: sidebarSurface.leadingAnchor),
            projects.view.trailingAnchor.constraint(equalTo: sidebarSurface.trailingAnchor),
            projects.view.topAnchor.constraint(equalTo: sidebarSurface.topAnchor),
            projects.view.bottomAnchor.constraint(equalTo: sidebarSurface.bottomAnchor),
            detail.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            detail.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            detail.view.topAnchor.constraint(equalTo: view.topAnchor),
            detail.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        detail.view.cornerConfiguration = .uniformCorners(radius: .containerConcentric())
        detail.view.clipsToBounds = true
        detail.view.layer.cornerCurve = .continuous
        detailShade.backgroundColor = .secondarySystemBackground
        detailShade.isUserInteractionEnabled = false
        detailShade.accessibilityElementsHidden = true
        detailShade.alpha = 0
        detailShade.frame = detail.view.bounds
        detailShade.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        detail.view.addSubview(detailShade)

        dismissButton.accessibilityLabel = "Close Projects"
        dismissButton.addAction(UIAction { [weak self] _ in self?.setOpen(false) }, for: .touchUpInside)
        dismissButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(dismissButton)
        NSLayoutConstraint.activate([
            dismissButton.leadingAnchor.constraint(equalTo: sidebarSurface.trailingAnchor),
            dismissButton.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            dismissButton.topAnchor.constraint(equalTo: view.topAnchor),
            dismissButton.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let openSwipe = UIPanGestureRecognizer(target: self, action: #selector(dragProjects(_:)))
        openSwipe.delegate = self
        openSwipe.cancelsTouchesInView = false
        detail.view.addGestureRecognizer(openSwipe)
        dismissButton.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(dragProjects(_:))))
        detail.view.accessibilityElementsHidden = true
        detail.view.isUserInteractionEnabled = false
        clearThread()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var touchedView = touch.view
        while let target = touchedView, target !== detail.view {
            if target is UIControl || target is UINavigationBar || target is UIToolbar || target is UITextView {
                return false
            }
            touchedView = target.superview
        }
        return true
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return true }
        let velocity = pan.velocity(in: view)
        return !isOpen && direction * velocity.x > abs(velocity.y)
    }

    func showError(_ title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        (isOpen ? sidebar : detail.visibleViewController)?.present(alert, animated: true)
    }

    func show(_ controller: UIViewController) {
        setDetail(controller)
        setOpen(false)
    }

    func clearThread(preselectedProjectID: UUID? = nil) {
        let composer = ComposerRootController()
        composer.loadsLocalHistory = false
        composer.title = "New Chat"
        composer.navigationItem.largeTitleDisplayMode = .inline
        composer.navigationItem.titleAlignment = .leading
        var selectedProjectID = preselectedProjectID ?? sidebar.defaultWorkspaceID()
        let selectedName = selectedProjectID.flatMap { id in
            sidebar.workspaceName(for: id)
        } ?? sidebar.defaultWorkspaceName()
        let picker = sidebar.makeWorkspacePickerButton(
            title: selectedName,
            selected: selectedProjectID
        ) { [weak self] projectID in
            selectedProjectID = projectID
            self?.clearThread(preselectedProjectID: projectID)
        }
        composer.onCreateRemoteThread = { [weak self] text, attachments in
            self?.sidebar.startNewChatAndSend(in: selectedProjectID ?? self?.sidebar.defaultWorkspaceID(), text: text, attachments: attachments)
        }
        picker.translatesAutoresizingMaskIntoConstraints = false
        composer.view.addSubview(picker)
        NSLayoutConstraint.activate([
            picker.centerXAnchor.constraint(equalTo: composer.view.centerXAnchor),
            picker.centerYAnchor.constraint(equalTo: composer.view.centerYAnchor, constant: -40)
        ])
        setDetail(composer)
    }

    private func setDetail(_ controller: UIViewController) {
        controller.navigationItem.largeTitleDisplayMode = .inline
        controller.navigationItem.titleAlignment = .leading
        controller.navigationItem.leftBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "sidebar.left"),
            primaryAction: UIAction(title: "Show Projects") { [weak self] _ in self?.setOpen(true) }
        )
        controller.navigationItem.leftBarButtonItem?.accessibilityIdentifier = "show-projects"
        controller.navigationItem.leftBarButtonItem?.accessibilityLabel = "Show Projects"
        UIView.performWithoutAnimation {
            detail.setViewControllers([controller], animated: false)
            detail.view.layoutIfNeeded()
            detail.view.bringSubviewToFront(detailShade)
        }
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        if lastLayoutSize != view.bounds.size {
            lastLayoutSize = view.bounds.size
            UIView.performWithoutAnimation {
                sidebarWidthConstraint.constant = sidebarWidth
                updatePresentation()
            }
        }
        if let screen = view.window?.windowScene?.screen {
            let getter = NSSelectorFromString("_displayCornerRadius")
            if let method = class_getInstanceMethod(type(of: screen), getter) {
                typealias RadiusGetter = @convention(c) (UIScreen, Selector) -> CGFloat
                let radius = unsafeBitCast(method_getImplementation(method), to: RadiusGetter.self)(screen, getter)
                if radius.isFinite, radius >= 0, radius != displayRadius {
                    displayRadius = radius
                    if ProcessInfo.processInfo.arguments.contains("--sidebar-fixture") {
                        NSLog("Sidebar fixture display corner radius: %.3f pt", radius)
                    }
                    detail.view.cornerConfiguration = .corners(radius: .fixed(Double(radius)))
                }
            }
        }
    }

    private func updatePresentation(animateScale: Bool = false) {
        detail.view.transform = CGAffineTransform(translationX: direction * sidebarWidth * progress, y: 0)
        detailShade.alpha = 0.3 * progress
        sidebarSurface.alpha = progress
        let scale = 0.95 + 0.05 * progress
        let targetTransform = CATransform3DMakeScale(scale, scale, 1)
        if animateScale {
            let fromTransform = sidebarSurface.layer.presentation()?.sublayerTransform ?? sidebarSurface.layer.sublayerTransform
            let spring = CASpringAnimation(keyPath: "sublayerTransform")
            spring.fromValue = fromTransform
            spring.toValue = targetTransform
            spring.mass = 1
            spring.stiffness = 300
            spring.damping = 34.64
            spring.duration = spring.settlingDuration
            sidebarSurface.layer.sublayerTransform = targetTransform
            sidebarSurface.layer.add(spring, forKey: "sidebarScale")
        } else {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            sidebarSurface.layer.removeAnimation(forKey: "sidebarScale")
            sidebarSurface.layer.sublayerTransform = targetTransform
            CATransaction.commit()
        }
    }

    func setContextMenuVisible(_ visible: Bool) {
        dismissButton.isUserInteractionEnabled = !visible
    }

    @objc private func dragProjects(_ gesture: UIPanGestureRecognizer) {
        let width = sidebarWidth
        guard width > 0 else { return }
        switch gesture.state {
        case .began:
            stopSettlingAtPresentation()
            dragStart = progress
        case .changed:
            let offset = direction * gesture.translation(in: view).x
            let next = max(0, min(1, dragStart + offset / width))
            if !isOpen && progress == dragStart && next > dragStart { detail.view.endEditing(true) }
            progress = next
            UIView.performWithoutAnimation { updatePresentation() }
        case .ended:
            let offset = direction * gesture.translation(in: view).x
            let finalProgress = max(0, min(1, dragStart + offset / width))
            guard finalProgress != dragStart else {
                setOpen(isOpen)
                return
            }
            setOpen(finalProgress >= 0.5)
        case .cancelled, .failed:
            setOpen(isOpen)
        default:
            break
        }
    }

    func setOpen(_ open: Bool) {
        let target: CGFloat = open ? 1 : 0
        guard progress != target || isOpen != open else { return }
        stopSettlingAtPresentation()
        if open && progress == 0 { detail.view.endEditing(true) }
        isOpen = open
        if !open { sidebar.setStatusUpdatesVisible(false) }
        progress = target
        dismissButton.isHidden = !open
        detail.view.accessibilityElementsHidden = open
        detail.view.isUserInteractionEnabled = !open
        sidebar.navigationController?.view.accessibilityElementsHidden = !open
        if UIAccessibility.isReduceMotionEnabled {
            UIView.performWithoutAnimation { updatePresentation() }
            if open { sidebar.setStatusUpdatesVisible(true) }
        } else {
            let animator = UIViewPropertyAnimator(duration: 0.3, timingParameters: UISpringTimingParameters())
            animator.addAnimations { [weak self] in self?.updatePresentation(animateScale: true) }
            animator.addCompletion { [weak self] position in
                guard position == .end else { return }
                self?.settling = nil
                if open { self?.sidebar.setStatusUpdatesVisible(true) }
            }
            settling = animator
            animator.startAnimation()
        }
    }

    private func stopSettlingAtPresentation() {
        guard let settling, settling.isRunning else { return }
        let x = detail.view.layer.presentation()?.affineTransform().tx ?? detail.view.transform.tx
        settling.stopAnimation(true)
        self.settling = nil
        if sidebarWidth > 0 {
            progress = max(0, min(1, direction * x / sidebarWidth))
        }
        UIView.performWithoutAnimation { updatePresentation() }
    }
}

private final class DSHLiveshareSignIn: UIViewController, WKNavigationDelegate {
    private let url: URL
    private let connection: DSHRemote
    private let onSignIn: (DSHRemote) -> Void
    private let browser = WKWebView()
    private var finished = false

    init(url: URL, connection: DSHRemote, onSignIn: @escaping (DSHRemote) -> Void) {
        self.url = url
        self.connection = connection
        self.onSignIn = onSignIn
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { nil }

    override func loadView() { view = browser }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Liveshare Sign-In"
        navigationItem.leftBarButtonItem = UIBarButtonItem(systemItem: .cancel, primaryAction: UIAction { [weak self] _ in
            self?.dismiss(animated: true)
        })
        browser.navigationDelegate = self
        browser.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        guard !finished, let pageURL = webView.url,
              pageURL.scheme == url.scheme, pageURL.host == url.host,
              pageURL.port == url.port else { return }
        Task { [weak self] in
            guard let self,
                  let html = try? await browser.evaluateJavaScript("document.documentElement.outerHTML") as? String,
                  html.contains("__DSH_LIVESHARE_VIEWER__") else { return }
            let cookies = await browser.configuration.websiteDataStore.httpCookieStore.allCookies()
            guard !finished, browser.url == pageURL, viewIfLoaded?.window != nil else { return }
            do {
                try connection.configureLiveshare(document: html, pageURL: pageURL, cookies: cookies)
                finished = true
                dismiss(animated: true) { [onSignIn, connection] in onSignIn(connection) }
            } catch {
                let alert = UIAlertController(title: "Couldn’t Connect to DSH",
                                              message: error.localizedDescription, preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                present(alert, animated: true)
            }
        }
    }
}
