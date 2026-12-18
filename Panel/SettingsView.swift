import SwiftUI
import AppKit

/// 代码反查状态
enum LookupState {
    case idle
    case loading
    case found(String)
    case notFound

    var isSearching: Bool {
        if case .loading = self { return true }
        return false
    }
}

/// 设置页：自选板块 → 自选基金 → 预警规则（标题在卡片外，对齐 macOS 系统设置风格）
struct SettingsView: View {
    @ObservedObject var controller: MenuBarController
    @State private var newSectorCode = ""
    @State private var sectorLookup: LookupState = .idle
    @State private var lastSearchedSectorCode = ""
    @State private var newFundCode = ""
    @State private var fundLookup: LookupState = .idle
    @State private var lastSearchedFundCode = ""
    @State private var showAddSector = false
    @State private var showAddFund = false
    @State private var message: String?

    /// 状态栏显示来源的绑定：nil（黄金）与板块代码统一成 String，供 DmMenuPicker 用。
    private var statusBarSourceBinding: Binding<String> {
        Binding(
            get: { controller.configStore.config.statusBarSource ?? "gold" },
            set: { newValue in
                controller.configStore.config.statusBarSource = (newValue == "gold") ? nil : newValue
                controller.updateStatusTitle()
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DmSpace.s24) {
                // ===== 自选板块 =====
                VStack(alignment: .leading, spacing: DmSpace.s6) {
                    sectionHeader(
                        title: "自选板块",
                    trailing: IconButton(iconName: showAddSector ? "minus" : "plus") {
                        withAnimation(.easeInOut(duration: DmMotion.fast)) {
                            showAddSector.toggle()
                        }
                    }
                    .help(showAddSector ? "收起" : "添加板块")
                    )

                    SettingsCard {
                        VStack(spacing: 0) {
                            if showAddSector {
                                SettingsRow(vertical: DmSpace.s10) {
                                    sectorAddRow
                                }
                                rowDivider
                            }
                            if controller.configStore.config.sectors.isEmpty {
                                Text("还没有板块，点击 + 添加")
                                    .font(.system(size: DmText.t12))
                                    .foregroundColor(Color.dmInk2)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, DmSpace.s14)
                            } else {
                                ForEach(Array(controller.configStore.config.sectors.enumerated()), id: \.element.code) { idx, s in
                                    SettingsRow {
                                        HStack {
                                            Text(s.name).font(.system(size: DmText.t13))
                                            Text(s.code).font(.system(size: DmText.t11)).foregroundColor(Color.dmInk2)
                                            Spacer()
                                        }
                                    }
                                    .contentShape(Rectangle())
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            let wasCurrent = (s.code == controller.currentSectorCode)
                                            controller.configStore.removeSector(s)
                                            // 删除的是当前板块：立即切到第一个，不等异步 refresh
                                            if wasCurrent {
                                                controller.currentSectorCode = controller.configStore.config.sectors.first?.code ?? "BK0475"
                                                Task { await controller.refreshSector(code: controller.currentSectorCode) }
                                            } else {
                                                Task { await controller.refresh() }
                                            }
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                                    if idx < controller.configStore.config.sectors.count - 1 {
                                        rowDivider
                                    }
                                }
                            }
                        }
                    }
                }

                // ===== 自选基金 =====
                VStack(alignment: .leading, spacing: DmSpace.s6) {
                    sectionHeader(
                        title: "自选基金",
                    trailing: IconButton(iconName: showAddFund ? "minus" : "plus") {
                        withAnimation(.easeInOut(duration: DmMotion.fast)) {
                            showAddFund.toggle()
                        }
                    }
                    .help(showAddFund ? "收起" : "添加基金")
                    )

                    SettingsCard {
                        VStack(spacing: 0) {
                            if showAddFund {
                                SettingsRow(vertical: DmSpace.s10) {
                                    fundAddRow
                                }
                                rowDivider
                            }
                            if controller.configStore.config.funds.isEmpty {
                                Text("还没有基金，点击 + 添加")
                                    .font(.system(size: DmText.t12))
                                    .foregroundColor(Color.dmInk2)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, DmSpace.s14)
                            } else {
                                ForEach(Array(controller.configStore.config.funds.enumerated()), id: \.element.code) { idx, f in
                                    SettingsRow {
                                        HStack {
                                            Text(f.name).font(.system(size: DmText.t13))
                                            Text(f.code).font(.system(size: DmText.t11)).foregroundColor(Color.dmInk2)
                                            Spacer()
                                        }
                                    }
                                    .contentShape(Rectangle())
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            controller.configStore.removeFund(f)
                                            Task { await controller.refresh() }
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                                    if idx < controller.configStore.config.funds.count - 1 {
                                        rowDivider
                                    }
                                }
                            }
                        }
                    }
                }

                // ===== 状态栏显示 =====
                VStack(alignment: .leading, spacing: DmSpace.s6) {
                    sectionHeader(title: "状态栏显示", trailing: EmptyView())

                    SettingsCard {
                        VStack(spacing: 0) {
                            SettingsRow {
                                HStack {
                                    Text("显示内容")
                                        .font(.system(size: DmText.t13))
                                    Spacer()
                                    DmMenuPicker(
                                        selection: statusBarSourceBinding,
                                        items: [DmMenuPicker<String>.Item(value: "gold", label: "黄金(CNY/g)")]
                                            + controller.configStore.config.sectors.map { .init(value: $0.code, label: $0.name) },
                                        style: .row
                                    )
                                }
                            }
                        }
                    }
                }

                // ===== 预警规则 =====
                VStack(alignment: .leading, spacing: DmSpace.s6) {
                    sectionHeader(
                        title: "预警规则",
                        trailing: IconButton(iconName: "plus") {
                            controller.showAddAlert = true
                        }
                        .help("添加规则")
                    )

                    SettingsCard {
                        AlertRuleList(controller: controller)
                    }
                }

                // ===== 关于 =====
                VStack(alignment: .leading, spacing: DmSpace.s6) {
                    sectionHeader(title: "关于", trailing: EmptyView())

                    SettingsCard {
                        VStack(spacing: 0) {
                            // 版本号
                            SettingsRow {
                                HStack {
                                    Text("当前版本")
                                        .font(.system(size: DmText.t13))
                                    Spacer()
                                    Text("v\(controller.updateChecker.currentVersion)")
                                        .font(.system(size: DmText.t13))
                                        .foregroundColor(Color.dmInk2)
                                }
                            }

                            rowDivider

                            // 自动检查更新开关
                            SettingsRow {
                                HStack {
                                    Text("自动检查更新")
                                        .font(.system(size: DmText.t13))
                                    Spacer()
                                    Toggle("", isOn: Binding(
                                        get: { controller.updateChecker.autoCheckEnabled },
                                        set: { controller.updateChecker.autoCheckEnabled = $0 }
                                    ))
                                    .labelsHidden()
                                    .toggleStyle(DmToggleStyle())
                                }
                            }
                            .contentShape(Rectangle())

                            rowDivider

                            // 立即检查
                            SettingsRow {
                                HStack {
                                    Text("检查最新版本")
                                        .font(.system(size: DmText.t13))
                                    Spacer()
                                    // 状态反馈
                                    if controller.updateChecker.manualCheckStatus != .idle {
                                        if controller.updateChecker.manualCheckStatus == .checking {
                                            Text("检查中…")
                                                .font(.system(size: DmText.t11))
                                                .foregroundColor(Color.dmInk2)
                                        } else {
                                            Text(statusText(controller.updateChecker.manualCheckStatus))
                                                .font(.system(size: DmText.t11))
                                                .foregroundColor(statusColor(controller.updateChecker.manualCheckStatus))
                                        }
                                    }
                                    Button {
                                        if controller.updateChecker.manualCheckStatus == .newVersion,
                                           let info = controller.updateChecker.availableUpdate,
                                           let url = URL(string: info.downloadUrl) {
                                            NSWorkspace.shared.open(url)
                                        } else {
                                            controller.updateChecker.manualCheck()
                                        }
                                    } label: {
                                        Text(controller.updateChecker.manualCheckStatus == .newVersion ? "前往下载" : "立即检查")
                                    }
                                    .buttonStyle(CompactButtonStyle(on: .card))
                                    .disabled(controller.updateChecker.isChecking)
                                }
                            }

                            rowDivider

                            // 官网：指应用自己在官网上的页面（works 下单独一页），不指
                            // 主站首页 —— 首页是作品集，指着它等于让用户再找一遍。
                            // 整行单动作：完整网址收进悬停提示，行尾外链图标（三端同款）
                            // 表示「点整行会跳出去」。
                            SiteLinkRow(
                                urlString: "https://dreamanual.com/works/invest-monitor.html",
                                help: "在浏览器中打开应用页面（dreamanual.com/works/invest-monitor.html）"
                            )

                            rowDivider

                            // 赞赏：整行链接行（与官网行同一组件、同一悬停形态）
                            SiteLinkRow(
                                urlString: "https://afdian.com/a/wuyifa001",
                                help: "在浏览器中打开赞赏页面（afdian.com/a/wuyifa001）",
                                title: "请我喝杯咖啡",
                                leadingIcon: "coffee",
                                tinted: true
                            )
                        }
                    }
                }

                // ===== 运行状态（只读）：回答「这份数从哪来、日历管到什么时候」 =====
                VStack(alignment: .leading, spacing: DmSpace.s6) {
                    sectionHeader(title: "运行状态", trailing: EmptyView())

                    SettingsCard {
                        // 多行内容收在一个 VStack 里：与页面其它卡片写法一致
                        VStack(spacing: 0) {
                            statusRow("交易日历", "覆盖至 \(TradingCalendar.coveredUntil)")
                            rowDivider
                            statusRow("黄金数据源", sourceName(controller.gold?.source))
                            rowDivider
                            statusRow("板块数据源", sourceName(controller.sector?.source))
                            rowDivider
                            statusRow("基金数据源", sourceName(controller.funds.first?.quote.source))

                            // 坏配置提示：不提示的话，用户只会发现自己少了两只基金
                            if controller.configStore.repairedCount > 0 {
                                rowDivider
                                SettingsRow {
                                    HStack(spacing: DmSpace.s6) {
                                        LucideIcon("warning", size: DmIcon.i12)
                                            .foregroundColor(Color.dmWarn)
                                        Text("\(controller.configStore.repairedCount) 项配置读取失败，已恢复默认")
                                            .font(.system(size: DmText.t12))
                                            .foregroundColor(Color.dmWarn)
                                        Spacer()
                                    }
                                }
                            }
                        }
                    }
                }

                // ===== 退出程序（独立卡片） =====
                VStack(alignment: .leading, spacing: DmSpace.s6) {
                    SettingsCard {
                        SettingsRow {
                            Button {
                                NSApplication.shared.terminate(nil)
                            } label: {
                                HStack(spacing: DmSpace.s6) {
                                    LucideIcon("power", size: DmIcon.i14)
                                    Text("退出投资监控")
                                        .font(.system(size: DmText.t13))
                                    Spacer()
                                }
                                .foregroundColor(Color.dmDanger)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                if let m = message {
                    Text(m)
                        .font(.system(size: DmText.t12))
                        .foregroundColor(Color.dmWarn)
                }
            }
            .padding(DmSpace.s16)
        }
        .frame(maxWidth: .infinity)
    }

    /// 区块标题行：标题在左、操作按钮在右（对齐 macOS 系统设置标题在卡片外的风格）
    /// 统一固定高度，消除有按钮/无按钮时的间距差异。行高取紧凑档（与 `IconButton` 同档）
    private func sectionHeader<Trailing: View>(title: String, trailing: Trailing) -> some View {
        HStack {
            Text(title)
                .font(.system(size: DmText.t13, weight: .semibold))
                .foregroundColor(Color.dmInk)
            Spacer()
            trailing
        }
        .frame(height: DmControl.h28)
    }

    /// 卡片内一行的统一容器：内边距 14/8 只在这里写一次（新增行的输入行取 10）。
    private struct SettingsRow<Content: View>: View {
        var vertical: CGFloat = DmSpace.s8
        @ViewBuilder let content: () -> Content

        var body: some View {
            content()
                .padding(.horizontal, DmSpace.s14)
                .padding(.vertical, vertical)
        }
    }

    /// 行间分隔线：统一取 0.4 透明度（与卡片底同色，压淡而不是消失）。
    private var rowDivider: some View {
        Divider().opacity(0.4)
    }

    // MARK: - 运行状态行

    /// 只读状态行：左标签右值
    private func statusRow(_ label: String, _ value: String) -> some View {
        SettingsRow {
            HStack {
                Text(label)
                    .font(.system(size: DmText.t13))
                Spacer()
                Text(value)
                    .font(.system(size: DmText.t13))
                    .foregroundColor(Color.dmInk2)
                    .lineLimit(1)
            }
        }
    }

    /// 数据源名：空串与 nil 都显示占位符，避免出现一行空白让人以为界面坏了
    private func sourceName(_ s: String?) -> String {
        guard let s, !s.isEmpty else { return "—" }
        return s
    }

    // MARK: - 更新检查状态文案

    private func statusText(_ status: UpdateChecker.ManualCheckStatus) -> String {
        switch status {
        case .idle: return ""
        case .checking: return "检查中…"
        case .upToDate: return "已是最新版本"
        case .newVersion: return "发现新版本"
        case .failed: return "检查失败，稍后再试"
        }
    }

    private func statusColor(_ status: UpdateChecker.ManualCheckStatus) -> Color {
        switch status {
        case .upToDate: return .dmOk
        case .newVersion: return .dmAccent
        case .failed: return .dmDanger
        default: return .dmInk2
        }
    }

    // MARK: - 添加板块

    private func lookupSector() {
        let code = newSectorCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard !code.isEmpty else { sectorLookup = .idle; return }
        sectorLookup = .loading
        lastSearchedSectorCode = code
        Task {
            let name = await LookupService.sectorName(code: code)
            await MainActor.run {
                if let name {
                    sectorLookup = .found(name)
                } else {
                    sectorLookup = .notFound
                }
            }
        }
    }

    private func addSector() {
        let code = newSectorCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard !code.isEmpty else { return }
        // 检查重复
        guard !controller.configStore.config.sectors.contains(where: { $0.code == code }) else {
            message = "板块已在自选里"
            return
        }
        // 优先用识别到的名称，识别失败则用代码作为名称
        let name: String
        if case let .found(n) = sectorLookup {
            name = n
        } else {
            name = code
        }
        controller.configStore.addSector(SectorConfig(code: code, name: name))
        newSectorCode = ""
        sectorLookup = .idle
        lastSearchedSectorCode = ""
        message = nil
        withAnimation(.easeInOut(duration: DmMotion.fast)) { showAddSector = false }
        Task { await controller.refresh() }
    }

    // MARK: - 添加基金

    private func lookupFund() {
        let code = newFundCode.trimmingCharacters(in: .whitespaces)
        guard !code.isEmpty else { fundLookup = .idle; return }
        fundLookup = .loading
        lastSearchedFundCode = code
        Task {
            let name = await LookupService.fundName(code: code)
            await MainActor.run {
                if let name {
                    fundLookup = .found(name)
                } else {
                    fundLookup = .notFound
                }
            }
        }
    }

    private func addFund() {
        let code = newFundCode.trimmingCharacters(in: .whitespaces)
        guard !code.isEmpty else { return }
        // 检查重复
        guard !controller.configStore.config.funds.contains(where: { $0.code == code }) else {
            message = "基金已在自选里"
            return
        }
        let name: String
        if case let .found(n) = fundLookup {
            name = n
        } else {
            name = code
        }
        controller.configStore.addFund(FundConfig(code: code, name: name))
        newFundCode = ""
        fundLookup = .idle
        lastSearchedFundCode = ""
        message = nil
        withAnimation(.easeInOut(duration: DmMotion.fast)) { showAddFund = false }
        Task { await controller.refresh() }
    }

    // MARK: - 添加表单行（展开时显示，只输入代码自动识别名称）

    private var sectorAddRow: some View {
        VStack(spacing: DmSpace.s6) {
            HStack(spacing: DmSpace.s8) {
                FormTextField(placeholder: "板块代码，如 BK0475", text: $newSectorCode, surface: .card, compact: true)
                    .onSubmit { lookupSector() }
                searchButton(
                    code: newSectorCode,
                    lastSearched: lastSearchedSectorCode,
                    isSearching: sectorLookup.isSearching,
                    action: { lookupSector() }
                )
            }
            lookupRow(state: sectorLookup, label: "板块")
        }
    }

    private var fundAddRow: some View {
        VStack(spacing: DmSpace.s6) {
            HStack(spacing: DmSpace.s8) {
                FormTextField(placeholder: "基金代码，如 161725", text: $newFundCode, surface: .card, compact: true)
                    .onSubmit { lookupFund() }
                searchButton(
                    code: newFundCode,
                    lastSearched: lastSearchedFundCode,
                    isSearching: fundLookup.isSearching,
                    action: { lookupFund() }
                )
            }
            lookupRow(state: fundLookup, label: "基金")
        }
    }

    /// 搜索按钮：与同行输入框等高（设置行内嵌统一标准档 32，2026-10-10 方案 A；
    /// 原先跟表单档 38），三种状态循环
    /// - 就绪态（代码未改 / 搜索完成）：无底色 + 主色放大镜
    /// - 待搜索态（代码已改尚未搜索）：主色底 + 深色放大镜
    /// - 搜索中：无底色 + 主色放大镜 + 旋转
    @ViewBuilder
    private func searchButton(code: String, lastSearched: String, isSearching: Bool, action: @escaping () -> Void) -> some View {
        let trimmed = code.trimmingCharacters(in: .whitespaces)
        let needsSearch = !trimmed.isEmpty && trimmed.uppercased() != lastSearched.uppercased() && !isSearching
        Button(action: action) {
            LucideIcon("search", size: DmIcon.i14)
                .foregroundColor(needsSearch ? Color.dmOnAccent : Color.dmAccent)
                .frame(width: DmControl.h32, height: DmControl.h32)
                .background(
                    RoundedRectangle(cornerRadius: DmRadius.r8)
                        .fill(needsSearch ? Color.dmAccentFill : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .disabled(trimmed.isEmpty || isSearching)
        .rotationEffect(isSearching ? .degrees(360) : .zero)
        .animation(isSearching ? .linear(duration: 1).repeatForever(autoreverses: false) : .easeInOut(duration: 0.2), value: isSearching)
        .help("按代码查询名称")
    }
    @ViewBuilder
    private func lookupRow(state: LookupState, label: String) -> some View {
        switch state {
        case .idle:
            EmptyView()
        case .loading:
            HStack(spacing: DmSpace.s4) {
                ProgressView()
                    .controlSize(.small)
                Text("查询中…")
                    .font(.system(size: DmText.t11))
                    .foregroundColor(Color.dmInk2)
            }
        case .found(let name):
            HStack(spacing: DmSpace.s6) {
                LucideIcon("check-circle", size: DmIcon.i10)
                    .foregroundColor(.down)
                Text(name)
                    .font(.system(size: DmText.t11))
                    .foregroundColor(Color.dmInk)
                Spacer()
                Button {
                    if label == "板块" {
                        addSector()
                    } else {
                        addFund()
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: DmText.t12))
                }
                .buttonStyle(CompactButtonStyle(on: .card))
                .help("添加\(label)")
            }
        case .notFound:
            HStack(spacing: DmSpace.s4) {
                    LucideIcon("warning", size: DmIcon.i10)
                    .foregroundColor(Color.dmWarn)
                Text("未找到该\(label)，请确认代码")
                    .font(.system(size: DmText.t11))
                    .foregroundColor(Color.dmInk2)
                Spacer()
                // 识别失败时仍允许手动添加（用代码作名称）
                Button {
                    if label == "板块" {
                        addSector()
                    } else {
                        addFund()
                    }
                } label: {
                    Text("仍要添加")
                }
                .buttonStyle(CompactButtonStyle(on: .card))
                .help("用代码作为名称添加")
            }
        }
    }
}

/// 设置页整行链接行（官网 / 赞赏）：整行单动作 —— 点哪儿都是打开同一个页面。
/// 悬停 = 卡内相邻一档：整行底抬 panel-3（r6 内嵌高亮），行尾外链图标
/// （square-arrow-out-up-right，三端同款）表示「点整行会跳出去」。
/// 完整网址收进悬停提示 —— 原先域名全文铺在行尾，是整行最长的元素。
struct SiteLinkRow: View {
    let urlString: String
    let help: String
    /// 行首文案，默认「官网」
    var title: String = "官网"
    /// 行首图标（赞赏行的咖啡杯）；nil = 无图标的中性行
    var leadingIcon: String? = nil
    /// 常亮强调态（赞赏行）：字与图标常态 accent，悬停提 accent-2
    /// —— 黄族 accent-2 压悬停底 panel-3 有 6.59，够 AA。
    var tinted: Bool = false

    @State private var hovered = false

    var body: some View {
        Button {
            if let url = URL(string: urlString) {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack {
                if let leadingIcon {
                    HStack(spacing: DmSpace.s4) {
                        LucideIcon(leadingIcon, size: DmIcon.i14)
                        Text(title)
                            .font(.system(size: DmText.t13))
                    }
                    .foregroundColor(hovered ? Color.dmAccent2 : Color.dmAccent)
                } else {
                    Text(title)
                        .font(.system(size: DmText.t13))
                        .foregroundColor(Color.dmInk)
                }
                Spacer()
                LucideIcon("square-arrow-out-up-right", size: DmIcon.i14)
                    .foregroundColor(hovered ? Color.dmAccent2 : Color.dmInk3)
            }
            .padding(.horizontal, DmSpace.s14)
            .padding(.vertical, DmSpace.s8)
            .background(
                RoundedRectangle(cornerRadius: DmRadius.r6)
                    .fill(hovered ? Color.dmPanel3 : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(help)
    }
}
