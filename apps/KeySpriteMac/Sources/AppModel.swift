import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var scripts: [AutomationScript] = []
    @Published var selectedScriptID: UUID?
    @Published var selectedStepID: UUID?
    @Published var isOnboardingPresented: Bool = false
    @Published private(set) var permissionSnapshot: PermissionSnapshot = .unknown
    @Published private(set) var recorderState: RecorderState = .idle
    @Published private(set) var runnerState: RunnerState = .idle
    @Published private(set) var recordedSteps: [AutomationStep] = []
    @Published private(set) var logEntries: [LogEntry] = []
    @Published private(set) var diagnostics: [DiagnosticItem] = []
    @Published private(set) var scheduleMinutesByScriptID: [UUID: Int] = [:]
    @Published private(set) var imageTemplates: [ImageTemplateAsset] = []
    @Published private(set) var ocrPreviewText: String = ""
    @Published private(set) var isRefreshingOCRPreview: Bool = false
    @Published var draftTextToType: String = ""
    @Published var draftBundleIdentifier: String = "com.apple.finder"
    @Published var draftURLString: String = "https://"
    @Published var draftOCRQuery: String = ""
    @Published var draftOCRTimeoutMilliseconds: Double = 5000
    @Published var draftImageTimeoutMilliseconds: Double = 5000
    @Published var draftSelectedTemplateID: UUID?
    @Published var draftAppleScript: String = """
tell application "Finder"
    activate
end tell
"""
    @Published var draftTagText: String = ""
    @Published var lastErrorMessage: String?

    let permissionService: PermissionService
    let scriptStore: ScriptStore
    let logStore: LogStore
    let imageTemplateStore: ImageTemplateStore

    private let recorder: EventRecorder
    private let runner: AutomationRunner
    private let hotkeyManager: HotkeyManager
    private let diagnosticsService: DiagnosticsService
    private let screenTextRecognizer: ScreenTextRecognizer
    private let imageMatcher: ImageMatcher
    private let processInfo: ProcessInfo
    private let userDefaults: UserDefaults
    private var inputMonitoringStateOverride: PermissionState?
    private var scheduledTasks: [UUID: Task<Void, Never>] = [:]
    private var didHandleInitialAppearance = false

    init(
        permissionService: PermissionService = PermissionService(),
        scriptStore: ScriptStore = ScriptStore(),
        logStore: LogStore = LogStore(),
        imageTemplateStore: ImageTemplateStore = ImageTemplateStore(),
        recorder: EventRecorder = EventRecorder(),
        hotkeyManager: HotkeyManager = HotkeyManager(),
        diagnosticsService: DiagnosticsService = DiagnosticsService(),
        screenTextRecognizer: ScreenTextRecognizer = ScreenTextRecognizer(),
        imageMatcher: ImageMatcher = ImageMatcher(),
        processInfo: ProcessInfo = .processInfo,
        userDefaults: UserDefaults = .standard
    ) {
        self.permissionService = permissionService
        self.scriptStore = scriptStore
        self.logStore = logStore
        self.imageTemplateStore = imageTemplateStore
        self.recorder = recorder
        self.screenTextRecognizer = screenTextRecognizer
        self.imageMatcher = imageMatcher
        self.runner = AutomationRunner(
            logStore: logStore,
            screenTextRecognizer: screenTextRecognizer,
            imageTemplateStore: imageTemplateStore,
            imageMatcher: imageMatcher
        )
        self.hotkeyManager = hotkeyManager
        self.diagnosticsService = diagnosticsService
        self.processInfo = processInfo
        self.userDefaults = userDefaults

        bindServices()
        reloadScripts()
        reloadImageTemplates()
        loadSchedules()
        refreshPermissions()
        refreshDiagnostics()
        self.hotkeyManager.install()

        if shouldRunRecorderSelfTest {
            runRecorderSelfTest()
        }
    }

    var selectedScript: AutomationScript? {
        guard let selectedScriptID else {
            return nil
        }

        return scripts.first(where: { $0.id == selectedScriptID })
    }

    var selectedStep: AutomationStep? {
        guard let selectedStepID, let selectedScript else {
            return nil
        }

        return selectedScript.steps.first(where: { $0.id == selectedStepID })
    }

    var scriptsDirectoryPath: String {
        scriptStore.directoryURL.path()
    }

    var currentRunLogPath: String? {
        logStore.currentRunURL?.path()
    }

    var templatesDirectoryPath: String {
        imageTemplateStore.directoryURL.path()
    }

    var activeScheduleSummary: String {
        let activeSchedules = scheduleMinutesByScriptID.values.filter { $0 > 0 }
        if activeSchedules.isEmpty {
            return "未开启"
        }

        return "\(activeSchedules.count) 个脚本已开启"
    }

    var needsInitialSetup: Bool {
        !isAccessibilityReady || !isScreenRecordingReady
    }

    func refreshPermissions() {
        permissionSnapshot = permissionService.refreshSnapshot(inputMonitoringStateOverride: inputMonitoringStateOverride)
        if isOnboardingPresented, !needsInitialSetup {
            isOnboardingPresented = false
        }
    }

    func refreshDiagnostics() {
        diagnostics = diagnosticsService.snapshot(
            scriptsDirectoryPath: scriptsDirectoryPath,
            templateCount: imageTemplates.count
        )
    }

    func reloadImageTemplates() {
        imageTemplates = imageTemplateStore.listTemplates()
        if draftSelectedTemplateID == nil || !imageTemplates.contains(where: { $0.id == draftSelectedTemplateID }) {
            draftSelectedTemplateID = imageTemplates.first?.id
        }
        refreshDiagnostics()
    }

    func presentOnboardingIfNeeded() {
        refreshPermissions()
        if needsInitialSetup && !userDefaults.bool(forKey: Self.onboardingPresentedStorageKey) {
            userDefaults.set(true, forKey: Self.onboardingPresentedStorageKey)
            isOnboardingPresented = true
        }
    }

    func handleInitialAppearance() {
        guard !didHandleInitialAppearance else {
            return
        }

        didHandleInitialAppearance = true

        if !shouldRunRecorderSelfTest {
            presentOnboardingIfNeeded()
        }
    }

    func dismissOnboarding() {
        isOnboardingPresented = false
    }

    func relaunchApplication() {
        let bundlePath = Bundle.main.bundleURL.path
        let escapedBundlePath = bundlePath.replacingOccurrences(of: "'", with: "'\\''")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = [
            "-lc",
            "sleep 1; open -n '\(escapedBundlePath)'"
        ]

        do {
            try process.run()
            NSApp.terminate(nil)
        } catch {
            present(error)
        }
    }

    func requestAccessibilityPrompt() {
        permissionService.requestAccessibilityPrompt()
        refreshPermissions()
        refreshDiagnostics()
    }

    func requestScreenRecordingPrompt() {
        permissionService.requestScreenRecordingPrompt()
        refreshPermissions()
        refreshDiagnostics()
    }

    func requestInputMonitoringPrompt() {
        permissionService.requestInputMonitoringPrompt()
        refreshPermissions()
        refreshDiagnostics()
    }

    func requestFinderAutomationPrompt() {
        let granted = permissionService.requestFinderAutomationPrompt()
        if granted {
            pushLog(.info, "Finder Automation 授权已可用。")
        } else {
            pushLog(.warning, "Finder Automation 尚未授权，或用户取消了授权。")
        }
        refreshPermissions()
        refreshDiagnostics()
    }

    func refreshOCRPreview() {
        guard isScreenRecordingReady else {
            requestScreenRecordingPrompt()
            present(AppModelError.screenRecordingRequired)
            return
        }

        isRefreshingOCRPreview = true
        let recognizer = screenTextRecognizer

        Task { [weak self] in
            guard let self else {
                return
            }

            defer {
                isRefreshingOCRPreview = false
            }

            do {
                let lines = try await Task.detached(priority: .userInitiated) {
                    try recognizer.recognizeCurrentScreenText()
                }.value
                ocrPreviewText = lines.joined(separator: "\n")
                pushLog(.info, "已刷新 OCR 预览，共识别 \(lines.count) 行。")
            } catch {
                present(error)
            }
        }
    }

    func copyOCRPreviewToClipboard() {
        guard !ocrPreviewText.isEmpty else {
            return
        }

        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ocrPreviewText, forType: .string)
        pushLog(.info, "OCR 预览已复制到剪贴板。")
    }

    func openPrivacyPane(anchor: String? = nil) {
        permissionService.openPrivacyPane(anchor: anchor)
    }

    func handleAppDidBecomeActive() {
        refreshPermissions()
        refreshDiagnostics()
    }

    func repairPermissionCache() {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else {
            present(AppModelError.permissionCacheRepairFailed("当前应用缺少 bundle identifier。"))
            return
        }

        do {
            try permissionService.resetPermissionCache(bundleIdentifier: bundleIdentifier)
            inputMonitoringStateOverride = nil
            refreshPermissions()
            refreshDiagnostics()
            pushLog(.warning, "已重置当前应用的辅助功能、屏幕录制和输入监控权限缓存。请重新授权。")
            openPrivacyPane(anchor: "Privacy_Accessibility")
        } catch {
            present(error)
        }
    }

    func openScriptsDirectory() {
        NSWorkspace.shared.activateFileViewerSelecting([scriptStore.directoryURL])
    }

    func openTemplatesDirectory() {
        NSWorkspace.shared.activateFileViewerSelecting([imageTemplateStore.directoryURL])
    }

    func openCurrentRunLogInFinder() {
        guard let currentRunURL = logStore.currentRunURL else {
            return
        }

        NSWorkspace.shared.activateFileViewerSelecting([currentRunURL])
    }

    func createScript() {
        let script = AutomationScript(name: "脚本 \(scripts.count + 1)")
        scripts.insert(script, at: 0)
        persist(script)
        selectScript(id: script.id)
        draftTagText = script.tags.joined(separator: ", ")
    }

    func duplicateSelectedScript() {
        guard var selectedScript else {
            return
        }

        selectedScript = AutomationScript(
            name: resolveImportedName(selectedScript.name + " 副本"),
            tags: selectedScript.tags,
            steps: selectedScript.steps
        )

        scripts.insert(selectedScript, at: 0)
        persist(selectedScript)
        selectScript(id: selectedScript.id)
    }

    func deleteSelectedScript() {
        guard let selectedScript else {
            return
        }

        do {
            try scriptStore.delete(scriptID: selectedScript.id)
            scripts.removeAll { $0.id == selectedScript.id }
            updateSchedule(for: selectedScript.id, minutes: 0)
            selectScript(id: scripts.first?.id)
            refreshDiagnostics()
        } catch {
            present(error)
        }
    }

    func deleteAllScripts() {
        let scriptIDs = scripts.map(\.id)

        do {
            try scriptIDs.forEach { try scriptStore.delete(scriptID: $0) }
            scriptIDs.forEach { updateSchedule(for: $0, minutes: 0) }
            scripts = []
            selectedScriptID = nil
            selectedStepID = nil
            draftTagText = ""
            refreshDiagnostics()
            pushLog(.info, "已删除全部脚本。")
        } catch {
            present(error)
        }
    }

    func importScripts() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ScriptStore.supportedTypes
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK else {
            return
        }

        var importedScripts: [AutomationScript] = []
        for url in panel.urls {
            do {
                let data = try Data(contentsOf: url)
                let decoded = try scriptStore.decodeScript(from: data)
                let imported = AutomationScript(
                    name: resolveImportedName(decoded.name),
                    tags: decoded.tags,
                    steps: decoded.steps
                )
                importedScripts.append(imported)
                persist(imported)
            } catch {
                present(error)
            }
        }

        if let first = importedScripts.first {
            selectScript(id: first.id)
            pushLog(.info, "已导入 \(importedScripts.count) 个脚本。")
        }
        refreshDiagnostics()
    }

    func exportSelectedScript() {
        guard let selectedScript else {
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = ScriptStore.supportedTypes
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = "\(selectedScript.name).keysprite.json"

        guard panel.runModal() == .OK, let url = panel.url else {
            return
        }

        do {
            try scriptStore.export(script: selectedScript, to: url)
            pushLog(.info, "已导出脚本到：\(url.path())")
        } catch {
            present(error)
        }
    }

    func importImageTemplates() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ImageTemplateStore.supportedTypes
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK else {
            return
        }

        do {
            for url in panel.urls {
                _ = try imageTemplateStore.importTemplate(from: url)
            }
            reloadImageTemplates()
            pushLog(.info, "已导入 \(panel.urls.count) 个图片模板。")
        } catch {
            present(error)
        }
    }

    func deleteImageTemplate(id: UUID) {
        do {
            try imageTemplateStore.deleteTemplate(id: id)
            reloadImageTemplates()
            pushLog(.info, "已删除图片模板。")
        } catch {
            present(error)
        }
    }

    func addStarterTemplates() {
        let templates = TemplateLibrary.starterScripts().map { template in
            AutomationScript(
                name: resolveImportedName(template.name),
                tags: template.tags,
                steps: template.steps
            )
        }

        templates.forEach { persist($0) }
        if let first = templates.first {
            selectScript(id: first.id)
        }
        pushLog(.info, "已添加 \(templates.count) 个模板脚本。")
        refreshDiagnostics()
    }

    func updateSelectedScriptName(_ newValue: String) {
        mutateSelectedScript { script in
            script.name = newValue.isEmpty ? "未命名脚本" : newValue
        }
    }

    func updateSelectedTags(_ csv: String) {
        draftTagText = csv
        let tags = csv
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        mutateSelectedScript { script in
            script.tags = tags
        }
    }

    func appendWaitStep() {
        appendStep(.wait(milliseconds: 1000))
    }

    func appendWaitForTextStep() {
        guard !draftOCRQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }

        appendStep(.waitForText(text: draftOCRQuery, timeoutMilliseconds: Int(draftOCRTimeoutMilliseconds.rounded())))
    }

    func appendWaitForImageStep() {
        guard let template = selectedTemplateReference() else {
            return
        }

        appendStep(.waitForImage(template: template, timeoutMilliseconds: Int(draftImageTimeoutMilliseconds.rounded())))
    }

    func appendClickAtCursor() {
        appendStep(.leftClick(point: Point2D(NSEvent.mouseLocation)))
    }

    func appendRightClickAtCursor() {
        appendStep(.rightClick(point: Point2D(NSEvent.mouseLocation)))
    }

    func appendTextStep() {
        guard !draftTextToType.isEmpty else {
            return
        }

        appendStep(.typeText(draftTextToType))
        draftTextToType = ""
    }

    func appendLaunchAppStep() {
        guard !draftBundleIdentifier.isEmpty else {
            return
        }

        appendStep(.launchApplication(bundleIdentifier: draftBundleIdentifier))
    }

    func appendOpenURLStep() {
        guard !draftURLString.isEmpty else {
            return
        }

        appendStep(.openURL(draftURLString))
    }

    func appendClickImageStep() {
        guard let template = selectedTemplateReference() else {
            return
        }

        appendStep(.clickImage(template: template))
    }

    func appendAppleScriptStep() {
        guard !draftAppleScript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }

        appendStep(.runAppleScript(draftAppleScript))
    }

    func appendCopyShortcut() {
        appendStep(.keyPress(keyCode: 8, modifiers: KeyModifiers(command: true)))
    }

    func appendPasteShortcut() {
        appendStep(.keyPress(keyCode: 9, modifiers: KeyModifiers(command: true)))
    }

    func selectStep(id: UUID) {
        selectedStepID = id
    }

    func selectScript(id: UUID?) {
        selectedScriptID = id
        draftTagText = selectedScript?.tags.joined(separator: ", ") ?? ""
        selectedStepID = selectedScript?.steps.first?.id
        refreshDiagnostics()
    }

    func scheduleMinutes(for scriptID: UUID?) -> Int {
        guard let scriptID else {
            return 0
        }

        return scheduleMinutesByScriptID[scriptID, default: 0]
    }

    func updateScheduleForSelectedScript(minutes: Int) {
        guard let selectedScriptID else {
            return
        }

        updateSchedule(for: selectedScriptID, minutes: minutes)
    }

    func toggleStep(id: UUID) {
        mutateSelectedScript { script in
            guard let index = script.steps.firstIndex(where: { $0.id == id }) else {
                return
            }

            script.steps[index].isEnabled.toggle()
        }
    }

    func moveStepUp(id: UUID) {
        mutateSelectedScript { script in
            guard let index = script.steps.firstIndex(where: { $0.id == id }), index > 0 else {
                return
            }

            script.steps.swapAt(index, index - 1)
        }
    }

    func moveStepDown(id: UUID) {
        mutateSelectedScript { script in
            guard let index = script.steps.firstIndex(where: { $0.id == id }), index < script.steps.count - 1 else {
                return
            }

            script.steps.swapAt(index, index + 1)
        }
    }

    func duplicateStep(id: UUID) {
        mutateSelectedScript { script in
            guard let index = script.steps.firstIndex(where: { $0.id == id }) else {
                return
            }

            let duplicate = AutomationStep(kind: script.steps[index].kind, isEnabled: script.steps[index].isEnabled)
            script.steps.insert(duplicate, at: index + 1)
            selectedStepID = duplicate.id
        }
    }

    func updateSelectedWait(milliseconds: Int) {
        updateSelectedStepKind { kind in
            guard case .wait = kind else { return kind }
            return .wait(milliseconds: max(0, milliseconds))
        }
    }

    func updateSelectedWaitForText(query: String, timeoutMilliseconds: Int) {
        updateSelectedStepKind { _ in
            .waitForText(text: query, timeoutMilliseconds: max(0, timeoutMilliseconds))
        }
    }

    func updateSelectedWaitForImage(templateID: UUID, timeoutMilliseconds: Int) {
        guard let template = templateReference(for: templateID) else {
            return
        }

        updateSelectedStepKind { _ in
            .waitForImage(template: template, timeoutMilliseconds: max(0, timeoutMilliseconds))
        }
    }

    func updateSelectedClickPoint(x: Double, y: Double, rightClick: Bool) {
        updateSelectedStepKind { _ in
            let point = Point2D(x: x, y: y)
            return rightClick ? .rightClick(point: point) : .leftClick(point: point)
        }
    }

    func updateSelectedKeyPress(keyCode: Int, modifiers: KeyModifiers) {
        updateSelectedStepKind { _ in
            .keyPress(keyCode: max(0, keyCode), modifiers: modifiers)
        }
    }

    func updateSelectedTypedText(_ text: String) {
        updateSelectedStepKind { _ in
            .typeText(text)
        }
    }

    func updateSelectedBundleIdentifier(_ bundleIdentifier: String) {
        updateSelectedStepKind { _ in
            .launchApplication(bundleIdentifier: bundleIdentifier)
        }
    }

    func updateSelectedURLString(_ urlString: String) {
        updateSelectedStepKind { _ in
            .openURL(urlString)
        }
    }

    func updateSelectedClickImage(templateID: UUID) {
        guard let template = templateReference(for: templateID) else {
            return
        }

        updateSelectedStepKind { _ in
            .clickImage(template: template)
        }
    }

    func updateSelectedAppleScript(_ script: String) {
        updateSelectedStepKind { _ in
            .runAppleScript(script)
        }
    }

    func deleteStep(id: UUID) {
        mutateSelectedScript { script in
            script.steps.removeAll { $0.id == id }
        }
        if selectedStepID == id {
            selectedStepID = selectedScript?.steps.first?.id
        }
    }

    func clearSelectedSteps() {
        mutateSelectedScript { script in
            script.steps = []
        }
        selectedStepID = nil
    }

    func startRecording() {
        guard isAccessibilityReady else {
            requestAccessibilityPrompt()
            present(AppModelError.accessibilityRequired)
            return
        }

        guard isInputMonitoringReady else {
            requestInputMonitoringPrompt()
            openPrivacyPane(anchor: "Privacy_ListenEvent")
            present(AppModelError.inputMonitoringRequired)
            return
        }

        do {
            recordedSteps = []
            try recorder.start()
            inputMonitoringStateOverride = .ready("录制器已成功创建全局事件监听。")
            recorderState = .recording(stepCount: 0)
            refreshPermissions()
            pushLog(.info, "录制开始。使用 F9 可结束录制。")
        } catch {
            if error.localizedDescription.contains("无法创建全局事件监听") {
                inputMonitoringStateOverride = .needsUserAction("录制器无法创建全局事件监听。请检查输入监控和辅助功能权限；如果系统里已经勾上但仍失败，可先用“修复权限缓存”后重新授权。")
            }
            refreshPermissions()
            if !isInputMonitoringReady {
                openPrivacyPane(anchor: "Privacy_ListenEvent")
            }
            present(error)
        }
    }

    func stopRecording(appendToSelectedScript: Bool) {
        let steps = recorder.stop()
        recorderState = .idle
        recordedSteps = steps
        pushLog(.info, "录制结束，共捕获 \(steps.count) 步。")

        guard appendToSelectedScript else {
            return
        }

        if selectedScript == nil {
            createScript()
        }

        mutateSelectedScript { script in
            script.steps.append(contentsOf: steps)
        }
        if selectedStepID == nil {
            selectedStepID = selectedScript?.steps.first?.id
        }
    }

    func runSelectedScript() {
        guard let selectedScript else {
            pushLog(.warning, "没有选中的脚本。")
            return
        }

        run(script: selectedScript)
    }

    func runSelectedStep() {
        guard let selectedStep else {
            pushLog(.warning, "没有选中的步骤。")
            return
        }

        let script = AutomationScript(name: "单步调试", steps: [selectedStep])
        run(script: script)
    }

    private func run(script: AutomationScript) {
        if scriptRequiresAccessibility(script), !isAccessibilityReady {
            requestAccessibilityPrompt()
            present(AppModelError.accessibilityRequired)
            return
        }

        if scriptRequiresScreenRecording(script), !isScreenRecordingReady {
            requestScreenRecordingPrompt()
            present(AppModelError.screenRecordingRequired)
            return
        }

        runner.run(script: script)
    }

    func stopRunningScript() {
        runner.stop()
        runnerState = .cancelled
        pushLog(.warning, "脚本已停止。")
    }

    private func appendStep(_ kind: StepKind) {
        if selectedScript == nil {
            createScript()
        }

        let step = AutomationStep(kind: kind)
        mutateSelectedScript { script in
            script.steps.append(step)
        }
        selectedStepID = step.id
    }

    private func reloadScripts() {
        scripts = scriptStore.loadScripts()
        if scripts.isEmpty && shouldSeedStarterScripts {
            let starters = TemplateLibrary.starterScripts()
            scripts = starters
            starters.forEach { persist($0) }
            userDefaults.set(true, forKey: Self.starterScriptsSeededStorageKey)
        } else if !scripts.isEmpty {
            userDefaults.set(true, forKey: Self.starterScriptsSeededStorageKey)
        }

        if selectedScriptID == nil || !scripts.contains(where: { $0.id == selectedScriptID }) {
            selectedScriptID = scripts.first?.id
        }

        draftTagText = selectedScript?.tags.joined(separator: ", ") ?? ""
        if selectedStepID == nil || !(selectedScript?.steps.contains(where: { $0.id == selectedStepID }) ?? false) {
            selectedStepID = selectedScript?.steps.first?.id
        }
        logEntries = logStore.entries
    }

    private func mutateSelectedScript(_ change: (inout AutomationScript) -> Void) {
        guard let selectedScriptID, let index = scripts.firstIndex(where: { $0.id == selectedScriptID }) else {
            return
        }

        change(&scripts[index])
        scripts[index].updatedAt = Date()
        persist(scripts[index])
        draftTagText = scripts[index].tags.joined(separator: ", ")
        refreshDiagnostics()
    }

    private func persist(_ script: AutomationScript) {
        do {
            try scriptStore.save(script: script)
            scripts.sort { $0.updatedAt > $1.updatedAt }
        } catch {
            present(error)
        }
    }

    private func present(_ error: Error) {
        lastErrorMessage = error.localizedDescription
        pushLog(.error, error.localizedDescription)
    }

    private func bindServices() {
        recorder.onStepRecorded = { [weak self] step in
            guard let self else {
                return
            }

            Task { @MainActor in
                self.recordedSteps.append(step)
                self.recorderState = .recording(stepCount: self.recordedSteps.count)
            }
        }

        recorder.onStatusChanged = { [weak self] message in
            guard let self else {
                return
            }

            Task { @MainActor in
                self.pushLog(.info, message)
            }
        }

        runner.onStateChange = { [weak self] state in
            guard let self else {
                return
            }

            Task { @MainActor in
                self.runnerState = state
                self.logEntries = self.logStore.entries
                self.refreshDiagnostics()
            }
        }

        hotkeyManager.onAction = { [weak self] action in
            guard let self else {
                return
            }

            Task { @MainActor in
                self.handleHotkey(action)
            }
        }
    }

    private func handleHotkey(_ action: HotkeyAction) {
        switch action {
        case .toggleRun:
            if case .running = runnerState {
                stopRunningScript()
            } else {
                runSelectedScript()
            }

        case .toggleRecord:
            switch recorderState {
            case .idle:
                startRecording()
            case .recording:
                stopRecording(appendToSelectedScript: true)
            }

        case .emergencyStop:
            stopRunningScript()
            if case .recording = recorderState {
                _ = recorder.stop()
                recorderState = .idle
            }
            pushLog(.warning, "已触发紧急停止。")
        }
    }

    private func pushLog(_ level: LogEntry.Level, _ message: String) {
        if logStore.currentRunURL == nil {
            logStore.clearVisibleEntries()
        }
        logStore.append(level: level, message: message)
        logEntries = logStore.entries
    }

    private var shouldRunRecorderSelfTest: Bool {
        processInfo.arguments.contains("--self-test-recorder")
    }

    private var recorderSelfTestOutputURL: URL {
        if let index = processInfo.arguments.firstIndex(of: "--self-test-output"),
           processInfo.arguments.indices.contains(index + 1)
        {
            return URL(fileURLWithPath: processInfo.arguments[index + 1])
        }

        return URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("keysprite-recorder-selftest.json")
    }

    private var recorderSelfTestStageURL: URL {
        recorderSelfTestOutputURL.deletingPathExtension().appendingPathExtension("stage.json")
    }

    private func runRecorderSelfTest() {
        writeRecorderSelfTestStage("started", message: "已进入录制器自检入口。")

        Task.detached { [recorderSelfTestOutputURL = recorderSelfTestOutputURL, recorderSelfTestStageURL = recorderSelfTestStageURL] in
            try? await Task.sleep(nanoseconds: 10_000_000_000)
            guard !FileManager.default.fileExists(atPath: recorderSelfTestOutputURL.path) else {
                return
            }

            let payload = """
            {"phase":"timeout","message":"录制器自检超过 10 秒仍未完成。"}
            """
            try? payload.data(using: .utf8)?.write(to: recorderSelfTestStageURL, options: .atomic)
        }

        Task { @MainActor in
            let report = await performRecorderSelfTest()
            writeRecorderSelfTestReport(report)
            NSApp.terminate(nil)
        }
    }

    private func performRecorderSelfTest() async -> RecorderSelfTestReport {
        writeRecorderSelfTestStage("refresh_permissions", message: "开始刷新权限快照。")
        refreshPermissions()

        let snapshot = permissionSnapshot
        let preflight = RecorderSelfTestReport.Preflight(
            accessibilityReady: isAccessibilityReady,
            inputMonitoringReady: isInputMonitoringReady,
            screenRecordingReady: isScreenRecordingReady
        )

        do {
            writeRecorderSelfTestStage("wait_window", message: "等待主窗口。")
            _ = try await waitForPrimaryWindowNumber()
            writeRecorderSelfTestStage("start_recorder", message: "主窗口已就绪，开始启动录制器。")
            recordedSteps = []
            try recorder.start()

            writeRecorderSelfTestStage("activate_target", message: "录制器已启动，准备切到目标应用。")
            try await activateSelfTestTargetApplication()
            writeRecorderSelfTestStage("inject_events", message: "目标应用已激活，开始注入合成事件。")
            try injectSelfTestEvents()
            writeRecorderSelfTestStage("await_capture", message: "合成事件已投递，等待录制结果。")
            try await Task.sleep(nanoseconds: 600_000_000)

            let capturedSteps = recorder.stop()
            let validation = validateRecorderSelfTest(steps: capturedSteps)
            writeRecorderSelfTestStage("captured", message: "录制器已停止，开始写入最终结果。")
            return RecorderSelfTestReport(
                success: validation.isSuccess,
                preflight: preflight,
                snapshot: snapshot,
                capturedStepCount: capturedSteps.count,
                capturedSteps: capturedSteps.map(\.title),
                errorMessage: validation.errorMessage
            )
        } catch {
            return RecorderSelfTestReport(
                success: false,
                preflight: preflight,
                snapshot: snapshot,
                capturedStepCount: recordedSteps.count,
                capturedSteps: recordedSteps.map(\.title),
                errorMessage: error.localizedDescription
            )
        }
    }

    private func waitForPrimaryWindowNumber() async throws -> Int {
        for _ in 0 ..< 30 {
            if let windowNumber = NSApp.windows.first?.windowNumber {
                return windowNumber
            }

            try await Task.sleep(nanoseconds: 100_000_000)
        }

        throw RecorderSelfTestError.windowUnavailable
    }

    private func activateSelfTestTargetApplication() async throws {
        guard
            let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
        else {
            throw RecorderSelfTestError.targetApplicationUnavailable("Finder")
        }

        finder.activate()
        try await Task.sleep(nanoseconds: 400_000_000)
    }

    private func injectSelfTestEvents() throws {
        guard let source = CGEventSource(stateID: .hidSystemState) else {
            throw RecorderSelfTestError.syntheticEventCreationFailed("event source")
        }

        let point = NSEvent.mouseLocation

        guard
            let mouseMove = CGEvent(mouseEventSource: source, mouseType: .mouseMoved, mouseCursorPosition: point, mouseButton: .left),
            let mouseDown = CGEvent(mouseEventSource: source, mouseType: .leftMouseDown, mouseCursorPosition: point, mouseButton: .left),
            let mouseUp = CGEvent(mouseEventSource: source, mouseType: .leftMouseUp, mouseCursorPosition: point, mouseButton: .left),
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false)
        else {
            throw RecorderSelfTestError.syntheticEventCreationFailed("hid event")
        }

        var payload = [UniChar(97)]
        keyDown.keyboardSetUnicodeString(stringLength: payload.count, unicodeString: &payload)
        keyUp.keyboardSetUnicodeString(stringLength: payload.count, unicodeString: &payload)

        mouseMove.post(tap: .cghidEventTap)
        mouseDown.post(tap: .cghidEventTap)
        mouseUp.post(tap: .cghidEventTap)
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
    }

    private func validateRecorderSelfTest(steps: [AutomationStep]) -> (isSuccess: Bool, errorMessage: String?) {
        if steps.isEmpty {
            return (false, "录制器已启动，但没有捕获到任何合成事件。")
        }

        let hasClick = steps.contains {
            if case .leftClick = $0.kind {
                return true
            }
            return false
        }

        let hasKeyPress = steps.contains {
            if case .keyPress = $0.kind {
                return true
            }
            return false
        }

        var missingKinds: [String] = []
        if !hasClick {
            missingKinds.append("鼠标点击")
        }
        if !hasKeyPress {
            missingKinds.append("键盘按键")
        }

        if missingKinds.isEmpty {
            return (true, nil)
        }

        return (false, "录制器未捕获到 \(missingKinds.joined(separator: "、"))。")
    }

    private func writeRecorderSelfTestReport(_ report: RecorderSelfTestReport) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(report)
            try data.write(to: recorderSelfTestOutputURL, options: .atomic)
        } catch {
            let fallback = """
            {"success":false,"errorMessage":"无法写入自检结果：\(error.localizedDescription.replacingOccurrences(of: "\"", with: "\\\""))"}
            """
            try? fallback.data(using: .utf8)?.write(to: recorderSelfTestOutputURL, options: .atomic)
        }
    }

    private func writeRecorderSelfTestStage(_ phase: String, message: String) {
        let payload = """
        {"phase":"\(phase)","message":"\(message.replacingOccurrences(of: "\"", with: "\\\""))"}
        """
        try? payload.data(using: .utf8)?.write(to: recorderSelfTestStageURL, options: .atomic)
    }

    private func loadSchedules() {
        let raw = userDefaults.dictionary(forKey: Self.scheduleStorageKey) as? [String: Int] ?? [:]
        scheduleMinutesByScriptID = raw.reduce(into: [:]) { result, item in
            if let uuid = UUID(uuidString: item.key) {
                result[uuid] = item.value
            }
        }

        let validScriptIDs = Set(scripts.map(\.id))
        scheduleMinutesByScriptID = scheduleMinutesByScriptID.filter { validScriptIDs.contains($0.key) && $0.value > 0 }
        persistSchedules()
        restartScheduledTasks()
    }

    private func updateSchedule(for scriptID: UUID, minutes: Int) {
        if minutes <= 0 {
            scheduleMinutesByScriptID.removeValue(forKey: scriptID)
            scheduledTasks[scriptID]?.cancel()
            scheduledTasks.removeValue(forKey: scriptID)
            pushLog(.info, "已关闭脚本定时执行。")
        } else {
            scheduleMinutesByScriptID[scriptID] = minutes
            pushLog(.info, "已设置脚本每 \(minutes) 分钟执行一次。")
        }

        persistSchedules()
        restartScheduledTasks()
    }

    private func persistSchedules() {
        let raw = scheduleMinutesByScriptID.reduce(into: [String: Int]()) { result, item in
            result[item.key.uuidString] = item.value
        }
        userDefaults.set(raw, forKey: Self.scheduleStorageKey)
    }

    private func restartScheduledTasks() {
        scheduledTasks.values.forEach { $0.cancel() }
        scheduledTasks.removeAll()

        for (scriptID, minutes) in scheduleMinutesByScriptID where minutes > 0 {
            scheduledTasks[scriptID] = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64(minutes) * 60 * 1_000_000_000)
                    guard !Task.isCancelled else {
                        break
                    }

                    self?.triggerScheduledRun(for: scriptID, minutes: minutes)
                }
            }
        }
    }

    private func triggerScheduledRun(for scriptID: UUID, minutes: Int) {
        guard scheduleMinutesByScriptID[scriptID] == minutes else {
            return
        }

        guard let script = scripts.first(where: { $0.id == scriptID }) else {
            return
        }

        if case .running = runnerState {
            pushLog(.warning, "定时触发已跳过，执行器当前仍在运行。")
            return
        }

        if scriptRequiresAccessibility(script), !isAccessibilityReady {
            pushLog(.warning, "定时执行跳过：缺少辅助功能权限。")
            return
        }

        pushLog(.info, "定时触发：\(script.name)")
        runner.run(script: script)
    }

    private var isAccessibilityReady: Bool {
        if case .ready = permissionSnapshot.accessibility {
            return true
        }
        return false
    }

    private var isScreenRecordingReady: Bool {
        if case .ready = permissionSnapshot.screenRecording {
            return true
        }
        return false
    }

    private var isInputMonitoringReady: Bool {
        if case .ready = permissionSnapshot.inputMonitoring {
            return true
        }
        return false
    }

    private func updateSelectedStepKind(_ transform: (StepKind) -> StepKind) {
        guard let selectedStepID else {
            return
        }

        mutateSelectedScript { script in
            guard let index = script.steps.firstIndex(where: { $0.id == selectedStepID }) else {
                return
            }

            script.steps[index].kind = transform(script.steps[index].kind)
        }
    }

    private func resolveImportedName(_ baseName: String) -> String {
        let trimmed = baseName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedBase = trimmed.isEmpty ? "导入脚本" : trimmed

        guard scripts.contains(where: { $0.name == resolvedBase }) else {
            return resolvedBase
        }

        var suffix = 2
        while scripts.contains(where: { $0.name == "\(resolvedBase) \(suffix)" }) {
            suffix += 1
        }
        return "\(resolvedBase) \(suffix)"
    }

    private func scriptRequiresAccessibility(_ script: AutomationScript) -> Bool {
        script.steps.contains { step in
            switch step.kind {
            case .leftClick, .rightClick, .clickImage, .keyPress, .typeText:
                return true
            case .wait, .waitForText, .waitForImage, .launchApplication, .openURL, .runAppleScript:
                return false
            }
        }
    }

    private func scriptRequiresScreenRecording(_ script: AutomationScript) -> Bool {
        script.steps.contains { step in
            switch step.kind {
            case .waitForText, .waitForImage, .clickImage:
                return true
            default:
                return false
            }
        }
    }

    private func selectedTemplateReference() -> TemplateReference? {
        guard let draftSelectedTemplateID else {
            return nil
        }

        return templateReference(for: draftSelectedTemplateID)
    }

    private func templateReference(for id: UUID) -> TemplateReference? {
        guard let asset = imageTemplates.first(where: { $0.id == id }) else {
            return nil
        }

        return TemplateReference(id: asset.id, name: asset.name)
    }

    private static let onboardingPresentedStorageKey = "KeySpriteMac.hasPresentedOnboarding"
    private static let scheduleStorageKey = "KeySpriteMac.scheduleMinutesByScriptID"
    private static let starterScriptsSeededStorageKey = "KeySpriteMac.hasSeededStarterScripts"

    private var shouldSeedStarterScripts: Bool {
        !userDefaults.bool(forKey: Self.starterScriptsSeededStorageKey)
    }
}

private struct RecorderSelfTestReport: Codable {
    struct Preflight: Codable {
        let accessibilityReady: Bool
        let inputMonitoringReady: Bool
        let screenRecordingReady: Bool
    }

    let success: Bool
    let preflight: Preflight
    let snapshot: PermissionSnapshotPayload
    let capturedStepCount: Int
    let capturedSteps: [String]
    let errorMessage: String?

    init(
        success: Bool,
        preflight: Preflight,
        snapshot: PermissionSnapshot,
        capturedStepCount: Int,
        capturedSteps: [String],
        errorMessage: String?
    ) {
        self.success = success
        self.preflight = preflight
        self.snapshot = PermissionSnapshotPayload(snapshot: snapshot)
        self.capturedStepCount = capturedStepCount
        self.capturedSteps = capturedSteps
        self.errorMessage = errorMessage
    }
}

private struct PermissionSnapshotPayload: Codable {
    let accessibility: String
    let screenRecording: String
    let inputMonitoring: String
    let automation: String

    init(snapshot: PermissionSnapshot) {
        accessibility = snapshot.accessibility.title + " | " + snapshot.accessibility.detail
        screenRecording = snapshot.screenRecording.title + " | " + snapshot.screenRecording.detail
        inputMonitoring = snapshot.inputMonitoring.title + " | " + snapshot.inputMonitoring.detail
        automation = snapshot.automation.title + " | " + snapshot.automation.detail
    }
}

private enum RecorderSelfTestError: LocalizedError {
    case windowUnavailable
    case targetApplicationUnavailable(String)
    case syntheticEventCreationFailed(String)

    var errorDescription: String? {
        switch self {
        case .windowUnavailable:
            return "录制器自检失败：无法拿到主窗口。"
        case let .targetApplicationUnavailable(name):
            return "录制器自检失败：无法激活 \(name)。"
        case let .syntheticEventCreationFailed(kind):
            return "录制器自检失败：无法创建 \(kind) 合成事件。"
        }
    }
}

private enum AppModelError: LocalizedError {
    case accessibilityRequired
    case inputMonitoringRequired
    case screenRecordingRequired
    case permissionCacheRepairFailed(String)

    var errorDescription: String? {
        switch self {
        case .accessibilityRequired:
            return "执行包含点击、按键或文本输入的脚本前，辅助功能权限必须已生效。如果你刚刚在系统设置里打开，请完全退出并重开应用。"
        case .inputMonitoringRequired:
            return "录制前输入监控必须已生效。如果你刚刚在系统设置里打开，请完全退出并重开应用。"
        case .screenRecordingRequired:
            return "执行 OCR/找图步骤前，屏幕录制权限必须已生效。如果你刚刚在系统设置里打开，请完全退出并重开应用。"
        case let .permissionCacheRepairFailed(message):
            return message
        }
    }
}
