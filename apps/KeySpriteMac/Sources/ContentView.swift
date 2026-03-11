import AppKit
import SwiftUI

private enum SidebarItem: String, CaseIterable, Hashable, Identifiable {
    case dashboard
    case scripts
    case logs
    case diagnostics
    case settings

    var title: String {
        switch self {
        case .dashboard:
            return "总览"
        case .scripts:
            return "脚本"
        case .logs:
            return "日志"
        case .diagnostics:
            return "诊断"
        case .settings:
            return "设置"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard:
            return "rectangle.grid.2x2"
        case .scripts:
            return "list.bullet.rectangle"
        case .logs:
            return "text.justify.left"
        case .diagnostics:
            return "stethoscope"
        case .settings:
            return "gearshape"
        }
    }

    var id: String {
        rawValue
    }
}

private let scheduleOptions = [0, 5, 15, 30, 60]

private enum ScriptsCompactPanel: String, CaseIterable, Identifiable {
    case editor
    case inspector

    var title: String {
        switch self {
        case .editor:
            return "脚本编辑"
        case .inspector:
            return "步骤检查"
        }
    }

    var id: String {
        rawValue
    }
}

struct ContentView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selectedSidebarItem: SidebarItem? = .dashboard

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selectedSidebarItem) { item in
                Label(item.title, systemImage: item.systemImage)
                    .tag(item)
            }
            .navigationTitle(Brand.shortName)
        } detail: {
            switch selectedSidebarItem ?? .dashboard {
            case .dashboard:
                DashboardView()
            case .scripts:
                ScriptsWorkspaceView()
            case .logs:
                LogsView()
            case .diagnostics:
                DiagnosticsView()
            case .settings:
                SettingsView()
            }
        }
        .alert("运行错误", isPresented: Binding(
            get: { model.lastErrorMessage != nil },
            set: { newValue in
                if !newValue {
                    model.lastErrorMessage = nil
                }
            }
        )) {
            Button("确定", role: .cancel) {
                model.lastErrorMessage = nil
            }
        } message: {
            Text(model.lastErrorMessage ?? "")
        }
        .sheet(isPresented: $model.isOnboardingPresented) {
            OnboardingView()
                .environmentObject(model)
        }
        .frame(minWidth: 860, minHeight: 640)
    }
}

private struct OnboardingView: View {
    private enum Step: Int, CaseIterable {
        case welcome = 1
        case permissions = 2

        var title: String {
            switch self {
            case .welcome:
                return "欢迎"
            case .permissions:
                return "权限配置"
            }
        }
    }

    @EnvironmentObject private var model: AppModel
    @State private var currentStep: Step = .welcome

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            header
            stepIndicator

            Group {
                switch currentStep {
                case .welcome:
                    welcomeStep
                case .permissions:
                    permissionsStep
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

            footerActions
        }
        .padding(28)
        .frame(minWidth: 760, minHeight: 560)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            BrandWordmark(height: 82, showCaption: true)
            Text("首次配置")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }

    private var stepIndicator: some View {
        HStack(spacing: 14) {
            ForEach(Step.allCases, id: \.rawValue) { step in
                HStack(spacing: 10) {
                    Circle()
                        .fill(step.rawValue <= currentStep.rawValue ? Color.accentColor : Color.secondary.opacity(0.25))
                        .frame(width: 12, height: 12)
                    Text("第 \(step.rawValue) 步 · \(step.title)")
                        .font(.headline)
                        .foregroundStyle(step == currentStep ? Color.primary : Color.secondary)
                }
            }
        }
    }

    private var welcomeStep: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("先快速认识一下这个工具。")
                .font(.title3.bold())

            Text("麻豆Hub按键精灵用于本地录制和执行桌面自动化脚本。你可以录制键鼠操作、编辑步骤、设置定时执行，并通过 OCR、找图、AppleScript 等方式驱动流程。")
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 12) {
                featureRow(title: "录制与回放", detail: "录制键盘、鼠标和等待时间，再回放成脚本。")
                featureRow(title: "脚本编辑", detail: "支持手动追加点击、按键、OCR、找图、打开链接等步骤。")
                featureRow(title: "本地运行", detail: "脚本和模板保存在本机，不走 App Store，不依赖云端。")
            }
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )

            Text("下一步会引导你完成权限配置。只有辅助功能和屏幕录制生效后，核心自动化功能才能正常工作。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var permissionsStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("第 2 步：引导设置权限")
                .font(.title3.bold())

            Text("为了让 \(Brand.productName) 能执行自动化脚本，需要先完成辅助功能、屏幕录制和输入监控配置。")
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 14) {
                checklistRow(title: "辅助功能", state: model.permissionSnapshot.accessibility)
                checklistRow(title: "屏幕录制", state: model.permissionSnapshot.screenRecording)
                checklistRow(title: "输入监控", state: model.permissionSnapshot.inputMonitoring)
                checklistRow(title: "自动化", state: model.permissionSnapshot.automation)
            }
            .padding(18)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )

            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Button("申请辅助功能") {
                        model.requestAccessibilityPrompt()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("申请屏幕录制") {
                        model.requestScreenRecordingPrompt()
                    }
                    .buttonStyle(.borderedProminent)

                    Button("申请输入监控") {
                        model.requestInputMonitoringPrompt()
                    }
                    .buttonStyle(.borderedProminent)
                }

                HStack(spacing: 12) {
                    Button("打开输入监控设置") {
                        model.openPrivacyPane(anchor: "Privacy_ListenEvent")
                    }
                    .buttonStyle(.bordered)

                    Button("打开自动化设置") {
                        model.openPrivacyPane(anchor: "Privacy_Automation")
                    }
                    .buttonStyle(.bordered)

                    Button("刷新状态") {
                        model.refreshPermissions()
                        model.refreshDiagnostics()
                    }
                    .buttonStyle(.bordered)

                    Button("修复权限缓存") {
                        model.repairPermissionCache()
                    }
                    .buttonStyle(.bordered)
                }
            }

            Text("说明：macOS 不允许应用代替你批准这些权限，系统弹窗和系统设置中的开关仍需你手动确认。若系统设置里已经勾上，但本应用仍显示未就绪，通常是旧版本残留的权限缓存没有匹配到当前签名，可用“修复权限缓存”后重新授权。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var footerActions: some View {
        HStack(spacing: 12) {
            if currentStep == .permissions {
                Button("上一步") {
                    currentStep = .welcome
                }
                .buttonStyle(.bordered)
            }

            Spacer()

            Button("稍后") {
                model.dismissOnboarding()
            }
            .buttonStyle(.bordered)

            if currentStep == .welcome {
                Button("下一步：设置权限") {
                    currentStep = .permissions
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private func checklistRow(title: String, state: PermissionState) -> some View {
        HStack {
            Circle()
                .fill(state.color)
                .frame(width: 10, height: 10)
            Text(title)
                .font(.headline)
            Spacer()
            Text(state.title)
                .foregroundStyle(state.color)
        }
    }

    private func featureRow(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            Text(detail)
                .foregroundStyle(.secondary)
        }
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BrandWordmark(height: 40)

            if let selectedScript = model.selectedScript {
                Text("当前脚本：\(selectedScript.name)")
                    .foregroundStyle(.secondary)

                let minutes = model.scheduleMinutes(for: selectedScript.id)
                Text(minutes > 0 ? "定时：每 \(minutes) 分钟" : "定时：未开启")
                    .foregroundStyle(.secondary)
            } else {
                Text("当前未选择脚本")
                    .foregroundStyle(.secondary)
            }

            Divider()

            Button("运行当前脚本 (F8)") {
                model.runSelectedScript()
            }

            Button("开始/结束录制 (F9)") {
                switch model.recorderState {
                case .idle:
                    model.startRecording()
                case .recording:
                    model.stopRecording(appendToSelectedScript: true)
                }
            }

            Button("紧急停止 (F10)") {
                model.stopRunningScript()
            }

            Divider()

            Button("刷新权限状态") {
                model.refreshPermissions()
                model.refreshDiagnostics()
            }

            Button("打开脚本目录") {
                model.openScriptsDirectory()
            }
        }
        .padding(14)
        .frame(width: 250)
    }
}

private struct HotkeyBanner: View {
    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "keyboard")
                .font(.title3.weight(.bold))
                .foregroundStyle(Brand.accentRed)

            Text("F8 运行/停止脚本，F9 开始/结束录制，F10 紧急停止。")
                .font(.title3.weight(.bold))
                .foregroundStyle(.primary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Brand.accentRed.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Brand.accentRed.opacity(0.35), lineWidth: 1)
        )
    }
}

private struct DashboardView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            brandHeroSection
            summarySection
            permissionSection
            onboardingSection
                quickActionSection
                templateSection
                diagnosticsPreviewSection
                hotkeySection
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .navigationTitle("总览")
    }

    private var brandHeroSection: some View {
        HStack(alignment: .center, spacing: 22) {
            BrandWordmark(height: 78, showCaption: true)

            VStack(alignment: .leading, spacing: 8) {
                Text(Brand.productName)
                    .font(.title.bold())
                Text("录制、编排、执行桌面自动化流程，把可重复操作收束成可复用脚本。")
                    .foregroundStyle(.secondary)
                Text("当前版本专注于本地执行、权限诊断和脚本工作台。")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Brand.accentRed)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Brand.accentRed.opacity(0.12), Color(nsColor: .windowBackgroundColor)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
    }

    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("当前状态")
                .font(.title2.bold())

            HStack(spacing: 16) {
                StatusCard(title: "执行器", value: model.runnerState.title, detail: model.runnerState.detail, color: model.runnerState.color)
                StatusCard(title: "录制器", value: model.recorderState.title, detail: "F9 开始/结束录制", color: .blue)
                StatusCard(title: "脚本数", value: "\(model.scripts.count)", detail: "本地 JSON 存储", color: .purple)
                StatusCard(title: "定时执行", value: model.activeScheduleSummary, detail: "应用常驻时自动触发", color: .orange)
            }
        }
    }

    private var permissionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("权限与能力")
                .font(.title2.bold())

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 240), spacing: 16)], spacing: 16) {
                PermissionCard(title: "Accessibility", state: model.permissionSnapshot.accessibility)
                PermissionCard(title: "Screen Recording", state: model.permissionSnapshot.screenRecording)
                PermissionCard(title: "Input Monitoring", state: model.permissionSnapshot.inputMonitoring)
                PermissionCard(title: "Automation", state: model.permissionSnapshot.automation)
            }
        }
    }

    private var onboardingSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("首次使用流程")
                .font(.title2.bold())

            Text("1. 先申请辅助功能、屏幕录制和输入监控。2. 录制时切到目标应用操作，按 F9 结束。3. 第一次控制 Finder 或 Safari 时，系统会弹出 Automation 授权。")
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button("打开输入监控设置") {
                    model.openPrivacyPane(anchor: "Privacy_ListenEvent")
                }

                Button("打开自动化设置") {
                    model.openPrivacyPane(anchor: "Privacy_Automation")
                }
            }
            .buttonStyle(.bordered)
        }
    }

    private var quickActionSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("快速操作")
                .font(.title2.bold())

            HStack(spacing: 12) {
                Button("刷新权限") {
                    model.refreshPermissions()
                    model.refreshDiagnostics()
                }

                Button("申请辅助功能") {
                    model.requestAccessibilityPrompt()
                }

                Button("申请屏幕录制") {
                    model.requestScreenRecordingPrompt()
                }

                Button("申请输入监控") {
                    model.requestInputMonitoringPrompt()
                }

                Button("触发 Finder 自动化") {
                    model.requestFinderAutomationPrompt()
                }

                Button("修复权限缓存") {
                    model.repairPermissionCache()
                }
            }
            .buttonStyle(.borderedProminent)

            HStack(spacing: 12) {
                Button("运行选中脚本") {
                    model.runSelectedScript()
                }

                Button("停止运行") {
                    model.stopRunningScript()
                }

                Button("开始录制") {
                    model.startRecording()
                }

                Button("结束录制并追加") {
                    model.stopRecording(appendToSelectedScript: true)
                }
            }
            .buttonStyle(.bordered)
        }
    }

    private var templateSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("模板脚本")
                .font(.title2.bold())

            Text("内置几个可直接试跑的模板，用来验证权限和执行链路。")
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button("追加模板脚本") {
                    model.addStarterTemplates()
                }

                Button("导入脚本") {
                    model.importScripts()
                }

                Button("导出当前脚本") {
                    model.exportSelectedScript()
                }
            }
            .buttonStyle(.bordered)
        }
    }

    private var diagnosticsPreviewSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("环境快照")
                .font(.title2.bold())

            ForEach(model.diagnostics.prefix(3)) { item in
                HStack {
                    Text(item.title)
                        .font(.headline)
                    Spacer()
                    Text(item.value)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var hotkeySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("全局热键")
                .font(.title2.bold())

            HotkeyBanner()
        }
    }
}

private struct ScriptsWorkspaceView: View {
    @EnvironmentObject private var model: AppModel
    @State private var compactPanel: ScriptsCompactPanel = .editor

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width

            Group {
                if width >= 1220 {
                    wideLayout
                } else if width >= 920 {
                    mediumLayout
                } else {
                    compactLayout
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .navigationTitle("脚本")
    }

    private var wideLayout: some View {
        HSplitView {
            scriptList
                .frame(minWidth: 280, idealWidth: 300, maxWidth: 340)

            ScriptEditorView()
                .frame(minWidth: 420, maxWidth: .infinity, maxHeight: .infinity)

            StepInspectorView()
                .frame(minWidth: 300, idealWidth: 320, maxWidth: 360)
        }
    }

    private var mediumLayout: some View {
        HSplitView {
            scriptList
                .frame(minWidth: 260, idealWidth: 280, maxWidth: 320)

            VSplitView {
                ScriptEditorView()
                    .frame(minHeight: 360, maxHeight: .infinity)

                StepInspectorView()
                    .frame(minHeight: 260, idealHeight: 300, maxHeight: 360)
            }
        }
    }

    private var compactLayout: some View {
        VStack(spacing: 0) {
            scriptList
                .frame(minHeight: 250, idealHeight: 290, maxHeight: 320)

            Divider()

            VStack(alignment: .leading, spacing: 16) {
                Picker("面板", selection: $compactPanel) {
                    ForEach(ScriptsCompactPanel.allCases) { panel in
                        Text(panel.title).tag(panel)
                    }
                }
                .pickerStyle(.segmented)

                Group {
                    switch compactPanel {
                    case .editor:
                        ScriptEditorView()
                    case .inspector:
                        StepInspectorView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(16)
        }
    }

    private var scriptList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("脚本库")
                    .font(.title3.bold())
                Spacer()
                Button {
                    model.createScript()
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            List(selection: Binding(
                get: { model.selectedScriptID },
                set: { model.selectScript(id: $0) }
            )) {
                ForEach(model.scripts) { script in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(script.name)
                            .font(.headline)
                            .lineLimit(1)
                            .truncationMode(.tail)

                        Text("\(script.steps.count) 步")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .tag(script.id)
                }
            }

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                Button("复制") {
                    model.duplicateSelectedScript()
                }

                Button("导入") {
                    model.importScripts()
                }

                Button("导出") {
                    model.exportSelectedScript()
                }

                Button("删除") {
                    model.deleteSelectedScript()
                }

                Button("清空全部", role: .destructive) {
                    model.deleteAllScripts()
                }
            }
            .buttonStyle(.bordered)
            .padding(16)
        }
    }
}

private struct ScriptEditorView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let script = model.selectedScript {
            VStack(spacing: 0) {
                primaryActionBar(script: script)

                Divider()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        metadataEditor(script: script)
                        recordingPanel
                        stepBuilderPanel
                        stepList(script: script)
                    }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        } else {
            ContentUnavailableView("没有脚本", systemImage: "tray", description: Text("先创建或选择一个脚本。"))
        }
    }

    private func primaryActionBar(script: AutomationScript) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("主操作")
                        .font(.title3.bold())

                    Text(script.name)
                        .font(.headline)

                    Text("\(script.steps.count) 步 · 进入脚本页后先看这里，运行和录制都在顶部。")
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(model.runnerState.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(model.runnerState.color)
            }

            HStack(spacing: 12) {
                Button {
                    model.runSelectedScript()
                } label: {
                    Label("运行脚本", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Button {
                    model.stopRunningScript()
                } label: {
                    Label("停止运行", systemImage: "stop.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }

            HStack(spacing: 12) {
                switch model.recorderState {
                case .idle:
                    Button {
                        model.startRecording()
                    } label: {
                        Label("开始录制", systemImage: "record.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                case .recording:
                    Button {
                        model.stopRecording(appendToSelectedScript: true)
                    } label: {
                        Label("结束并追加", systemImage: "square.and.arrow.down")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)

                    Button {
                        model.stopRecording(appendToSelectedScript: false)
                    } label: {
                        Label("结束但不保存", systemImage: "xmark.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                }
            }

            HotkeyBanner()
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial)
    }

    private func metadataEditor(script: AutomationScript) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("脚本信息")
                .font(.title3.bold())

            TextField("脚本名称", text: Binding(
                get: { script.name },
                set: { model.updateSelectedScriptName($0) }
            ))
            .textFieldStyle(.roundedBorder)

            TextField("标签，逗号分隔", text: Binding(
                get: { model.draftTagText },
                set: { model.updateSelectedTags($0) }
            ))
            .textFieldStyle(.roundedBorder)

            Picker("定时执行", selection: Binding(
                get: { model.scheduleMinutes(for: script.id) },
                set: { model.updateScheduleForSelectedScript(minutes: $0) }
            )) {
                ForEach(scheduleOptions, id: \.self) { minutes in
                    if minutes == 0 {
                        Text("关闭").tag(0)
                    } else {
                        Text("每 \(minutes) 分钟").tag(minutes)
                    }
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private var recordingPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("录制器")
                .font(.title3.bold())

            Text("录制状态：\(model.recorderState.title)")
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button("开始录制") {
                    model.startRecording()
                }

                Button("结束并追加到脚本") {
                    model.stopRecording(appendToSelectedScript: true)
                }

                Button("结束但不保存") {
                    model.stopRecording(appendToSelectedScript: false)
                }
            }
            .buttonStyle(.bordered)

            if !model.recordedSteps.isEmpty {
                Text("最近录制：\(model.recordedSteps.count) 步")
                    .font(.subheadline.weight(.semibold))

                ForEach(model.recordedSteps.suffix(5)) { step in
                    Text("• \(step.title) - \(step.detail)")
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var stepBuilderPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("手动追加步骤")
                .font(.title3.bold())

            HStack(spacing: 10) {
                Button("等待 1 秒") {
                    model.appendWaitStep()
                }

                Button("等待屏幕文字") {
                    model.appendWaitForTextStep()
                }

                Button("当前光标左键") {
                    model.appendClickAtCursor()
                }

                Button("当前光标右键") {
                    model.appendRightClickAtCursor()
                }

                Button("Cmd+C") {
                    model.appendCopyShortcut()
                }

                Button("Cmd+V") {
                    model.appendPasteShortcut()
                }
            }
            .buttonStyle(.bordered)

            HStack(spacing: 12) {
                TextField("输入文本", text: $model.draftTextToType)
                    .textFieldStyle(.roundedBorder)

                Button("追加文本输入") {
                    model.appendTextStep()
                }
            }

            HStack(spacing: 12) {
                TextField("等待文字，例如 登录成功", text: $model.draftOCRQuery)
                    .textFieldStyle(.roundedBorder)

                VStack(alignment: .leading, spacing: 4) {
                    Text("超时 \(Int(model.draftOCRTimeoutMilliseconds)) ms")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Slider(value: $model.draftOCRTimeoutMilliseconds, in: 1000...20000, step: 500)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("图片模板")
                        .font(.subheadline.weight(.semibold))

                    Spacer()

                    Button("导入模板") {
                        model.importImageTemplates()
                    }
                    .buttonStyle(.bordered)
                }

                if model.imageTemplates.isEmpty {
                    Text("还没有图片模板。先导入一张按钮、图标或局部截图。")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("模板", selection: Binding(
                        get: { model.draftSelectedTemplateID },
                        set: { model.draftSelectedTemplateID = $0 }
                    )) {
                        ForEach(model.imageTemplates) { template in
                            Text(template.name).tag(Optional(template.id))
                        }
                    }
                    .pickerStyle(.menu)

                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("图片超时 \(Int(model.draftImageTimeoutMilliseconds)) ms")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Slider(value: $model.draftImageTimeoutMilliseconds, in: 1000...20000, step: 500)
                        }

                        Button("等待图片") {
                            model.appendWaitForImageStep()
                        }

                        Button("图片点击") {
                            model.appendClickImageStep()
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                TextField("启动应用 Bundle ID，例如 com.apple.finder", text: $model.draftBundleIdentifier)
                    .textFieldStyle(.roundedBorder)

                Button("追加启动应用") {
                    model.appendLaunchAppStep()
                }
            }

            HStack(spacing: 12) {
                TextField("打开链接，例如 https://example.com", text: $model.draftURLString)
                    .textFieldStyle(.roundedBorder)

                Button("追加打开链接") {
                    model.appendOpenURLStep()
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("AppleScript")
                    .font(.subheadline.weight(.semibold))

                TextField("AppleScript", text: $model.draftAppleScript, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(5...10)

                Button("追加 AppleScript") {
                    model.appendAppleScriptStep()
                }
                .buttonStyle(.bordered)
            }

            HStack(spacing: 12) {
                Button("清空步骤") {
                    model.clearSelectedSteps()
                }
            }
            .buttonStyle(.bordered)
        }
    }

    private func stepList(script: AutomationScript) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("步骤列表")
                .font(.title3.bold())

            if script.steps.isEmpty {
                Text("当前脚本还没有步骤。可以先录制，或手动追加几个动作。")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(script.steps.enumerated()), id: \.element.id) { index, step in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1)")
                            .font(.headline.monospacedDigit())
                            .frame(width: 28)

                        VStack(alignment: .leading, spacing: 4) {
                            Text(step.title)
                                .font(.headline)
                            Text(step.detail)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Toggle("", isOn: Binding(
                            get: { step.isEnabled },
                            set: { _ in model.toggleStep(id: step.id) }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()

                        Button {
                            model.moveStepUp(id: step.id)
                        } label: {
                            Image(systemName: "arrow.up")
                        }

                        Button {
                            model.moveStepDown(id: step.id)
                        } label: {
                            Image(systemName: "arrow.down")
                        }

                        Button {
                            model.duplicateStep(id: step.id)
                        } label: {
                            Image(systemName: "plus.square.on.square")
                        }

                        Button(role: .destructive) {
                            model.deleteStep(id: step.id)
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(step.id == model.selectedStepID ? Color.accentColor.opacity(0.15) : Color(nsColor: .controlBackgroundColor))
                    )
                    .contentShape(Rectangle())
                    .onTapGesture {
                        model.selectStep(id: step.id)
                    }
                }
            }
        }
    }
}

private struct StepInspectorView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("步骤检查器")
                    .font(.title3.bold())
                    .padding(.top, 24)

                if let step = model.selectedStep {
                    inspector(for: step)
                } else {
                    ContentUnavailableView("没有选中步骤", systemImage: "slider.horizontal.3", description: Text("点击左侧某一步后，可在这里修改参数。"))
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 24)
        }
    }

    @ViewBuilder
    private func inspector(for step: AutomationStep) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(step.title)
                .font(.headline)

            Button("只运行这一步") {
                model.runSelectedStep()
            }
            .buttonStyle(.borderedProminent)

            switch step.kind {
            case let .wait(milliseconds):
                LabeledContent("毫秒", value: "\(milliseconds)")
                Slider(
                    value: Binding(
                        get: { Double(milliseconds) },
                        set: { model.updateSelectedWait(milliseconds: Int($0.rounded())) }
                    ),
                    in: 0...10_000,
                    step: 100
                )

            case let .waitForText(text, timeoutMilliseconds):
                TextField("等待文字", text: Binding(
                    get: { text },
                    set: { model.updateSelectedWaitForText(query: $0, timeoutMilliseconds: timeoutMilliseconds) }
                ))
                .textFieldStyle(.roundedBorder)

                LabeledContent("超时", value: "\(timeoutMilliseconds) ms")
                Slider(
                    value: Binding(
                        get: { Double(timeoutMilliseconds) },
                        set: { model.updateSelectedWaitForText(query: text, timeoutMilliseconds: Int($0.rounded())) }
                    ),
                    in: 1000...20000,
                    step: 500
                )

            case let .waitForImage(template, timeoutMilliseconds):
                imageTemplatePicker(selectedTemplateID: template.id) { templateID in
                    model.updateSelectedWaitForImage(templateID: templateID, timeoutMilliseconds: timeoutMilliseconds)
                }

                LabeledContent("超时", value: "\(timeoutMilliseconds) ms")
                Slider(
                    value: Binding(
                        get: { Double(timeoutMilliseconds) },
                        set: { model.updateSelectedWaitForImage(templateID: template.id, timeoutMilliseconds: Int($0.rounded())) }
                    ),
                    in: 1000...20000,
                    step: 500
                )

            case let .leftClick(point):
                pointEditor(point: point, rightClick: false)

            case let .rightClick(point):
                pointEditor(point: point, rightClick: true)

            case let .clickImage(template):
                imageTemplatePicker(selectedTemplateID: template.id) { templateID in
                    model.updateSelectedClickImage(templateID: templateID)
                }

            case let .keyPress(keyCode, modifiers):
                keyPressEditor(keyCode: keyCode, modifiers: modifiers)

            case let .typeText(text):
                TextField("文本", text: Binding(
                    get: { text },
                    set: { model.updateSelectedTypedText($0) }
                ), axis: .vertical)
                .textFieldStyle(.roundedBorder)

            case let .launchApplication(bundleIdentifier):
                TextField("Bundle ID", text: Binding(
                    get: { bundleIdentifier },
                    set: { model.updateSelectedBundleIdentifier($0) }
                ))
                .textFieldStyle(.roundedBorder)

            case let .openURL(urlString):
                TextField("URL", text: Binding(
                    get: { urlString },
                    set: { model.updateSelectedURLString($0) }
                ))
                .textFieldStyle(.roundedBorder)

            case let .runAppleScript(script):
                TextField("AppleScript", text: Binding(
                    get: { script },
                    set: { model.updateSelectedAppleScript($0) }
                ), axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(5...12)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }

    private func imageTemplatePicker(selectedTemplateID: UUID, onChange: @escaping (UUID) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("模板", selection: Binding(
                get: { selectedTemplateID },
                set: { onChange($0) }
            )) {
                ForEach(model.imageTemplates) { template in
                    Text(template.name).tag(template.id)
                }
            }
            .pickerStyle(.menu)

            if model.imageTemplates.isEmpty {
                Text("没有可用模板，请先在脚本编辑器或诊断页导入。")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func pointEditor(point: Point2D, rightClick: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                TextField("X", value: Binding(
                    get: { point.x },
                    set: { model.updateSelectedClickPoint(x: $0, y: point.y, rightClick: rightClick) }
                ), format: .number.precision(.fractionLength(0)))
                .textFieldStyle(.roundedBorder)

                TextField("Y", value: Binding(
                    get: { point.y },
                    set: { model.updateSelectedClickPoint(x: point.x, y: $0, rightClick: rightClick) }
                ), format: .number.precision(.fractionLength(0)))
                .textFieldStyle(.roundedBorder)
            }

            Button("写入当前鼠标位置") {
                let currentPoint = NSEvent.mouseLocation
                model.updateSelectedClickPoint(x: currentPoint.x, y: currentPoint.y, rightClick: rightClick)
            }
            .buttonStyle(.bordered)
        }
    }

    private func keyPressEditor(keyCode: Int, modifiers: KeyModifiers) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("KeyCode", value: Binding(
                get: { keyCode },
                set: { model.updateSelectedKeyPress(keyCode: $0, modifiers: modifiers) }
            ), format: .number)
            .textFieldStyle(.roundedBorder)

            Toggle("Command", isOn: Binding(
                get: { modifiers.command },
                set: { model.updateSelectedKeyPress(keyCode: keyCode, modifiers: KeyModifiers(command: $0, option: modifiers.option, control: modifiers.control, shift: modifiers.shift)) }
            ))

            Toggle("Option", isOn: Binding(
                get: { modifiers.option },
                set: { model.updateSelectedKeyPress(keyCode: keyCode, modifiers: KeyModifiers(command: modifiers.command, option: $0, control: modifiers.control, shift: modifiers.shift)) }
            ))

            Toggle("Control", isOn: Binding(
                get: { modifiers.control },
                set: { model.updateSelectedKeyPress(keyCode: keyCode, modifiers: KeyModifiers(command: modifiers.command, option: modifiers.option, control: $0, shift: modifiers.shift)) }
            ))

            Toggle("Shift", isOn: Binding(
                get: { modifiers.shift },
                set: { model.updateSelectedKeyPress(keyCode: keyCode, modifiers: KeyModifiers(command: modifiers.command, option: modifiers.option, control: modifiers.control, shift: $0)) }
            ))
        }
    }
}

private struct LogsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("运行日志")
                    .font(.title2.bold())

                Spacer()

                if model.currentRunLogPath != nil {
                    Button("在 Finder 中打开日志") {
                        model.openCurrentRunLogInFinder()
                    }
                }
            }

            if model.logEntries.isEmpty {
                ContentUnavailableView("暂无日志", systemImage: "doc.plaintext", description: Text("运行一次脚本后，这里会显示执行日志。"))
            } else {
                List(model.logEntries) { entry in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(entry.level.rawValue)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(entry.level.color)
                            Text(entry.timestamp.formatted(date: .omitted, time: .standard))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Text(entry.message)
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(24)
        .navigationTitle("日志")
    }
}

private struct DiagnosticsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("诊断")
                        .font(.title2.bold())
                    Spacer()
                    Button("刷新") {
                        model.refreshPermissions()
                        model.refreshDiagnostics()
                    }
                }

                ForEach(model.diagnostics) { item in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(item.title)
                                .font(.headline)
                            Spacer()
                            Text(item.value)
                                .foregroundStyle(.secondary)
                        }

                        Text(item.detail)
                            .foregroundStyle(.secondary)
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    )
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("OCR 预览")
                            .font(.headline)

                        Spacer()

                        if model.isRefreshingOCRPreview {
                            ProgressView()
                                .controlSize(.small)
                        }

                        Button("刷新 OCR") {
                            model.refreshOCRPreview()
                        }

                        Button("复制文字") {
                            model.copyOCRPreviewToClipboard()
                        }
                        .disabled(model.ocrPreviewText.isEmpty)
                    }

                    Text(model.ocrPreviewText.isEmpty ? "尚未识别屏幕文字。" : model.ocrPreviewText)
                        .textSelection(.enabled)
                        .font(.system(.body, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color(nsColor: .controlBackgroundColor))
                        )
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("图片模板")
                            .font(.headline)

                        Spacer()

                        Button("导入模板") {
                            model.importImageTemplates()
                        }

                        Button("打开模板目录") {
                            model.openTemplatesDirectory()
                        }
                    }

                    if model.imageTemplates.isEmpty {
                        Text("暂无图片模板。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(model.imageTemplates) { template in
                            HStack {
                                Text(template.name)
                                Spacer()
                                Text(template.fileURL.lastPathComponent)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Button(role: .destructive) {
                                    model.deleteImageTemplate(id: template.id)
                                } label: {
                                    Image(systemName: "trash")
                                }
                            }
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                            )
                        }
                    }
                }
            }
            .padding(24)
        }
        .navigationTitle("诊断")
    }
}

private struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("存储") {
                LabeledContent("脚本目录", value: model.scriptsDirectoryPath)
                LabeledContent("模板目录", value: model.templatesDirectoryPath)

                Button("打开脚本目录") {
                    model.openScriptsDirectory()
                }

                Button("打开模板目录") {
                    model.openTemplatesDirectory()
                }

                if let currentRunLogPath = model.currentRunLogPath {
                    LabeledContent("当前日志", value: currentRunLogPath)
                }
            }

            Section("权限快捷入口") {
                Button("打开辅助功能设置") {
                    model.openPrivacyPane(anchor: "Privacy_Accessibility")
                }

                Button("打开输入监控设置") {
                    model.openPrivacyPane(anchor: "Privacy_ListenEvent")
                }

                Button("申请输入监控") {
                    model.requestInputMonitoringPrompt()
                }

                Button("打开屏幕录制设置") {
                    model.openPrivacyPane(anchor: "Privacy_ScreenCapture")
                }

                Button("打开自动化设置") {
                    model.openPrivacyPane(anchor: "Privacy_Automation")
                }

                Button("修复权限缓存并重新授权") {
                    model.repairPermissionCache()
                }

                Button("重启应用以刷新权限状态") {
                    model.relaunchApplication()
                }
            }

            Section("文件管理") {
                Button("导入脚本") {
                    model.importScripts()
                }

                Button("导出当前脚本") {
                    model.exportSelectedScript()
                }
            }

            Section("说明") {
                Text("这是本地自用版本，不做云同步，不走 App Store。")
                Text("第一次真正控制其他应用时，macOS 仍然会要求你手动批准相关权限。")
            }
        }
        .padding(24)
        .navigationTitle("设置")
    }
}

private struct StatusCard: View {
    let title: String
    let value: String
    let detail: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.title3.bold())
                .foregroundStyle(color)

            Text(detail)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }
}

private struct PermissionCard: View {
    let title: String
    let state: PermissionState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.headline)

                Spacer()

                Text(state.title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(state.color)
            }

            Text(state.detail)
                .foregroundStyle(.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
    }
}
