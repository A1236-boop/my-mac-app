import SwiftUI
import AppKit
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var doc: ProjectDoc = Store.load()
    @State private var tab: Int = 0
    @State private var ocrReport: String = ""
    @State private var showOCRAlert: Bool = false
    @State private var toast: String = ""
    @State private var previewScale: CGFloat = 0.8

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            TabView(selection: $tab) {
                overviewTab.tag(0).tabItem { Label("一页纸总览", systemImage: "doc.text.image") }
                infoTab.tag(1).tabItem { Label("信息录入", systemImage: "text.cursor") }
                tasksTab.tag(2).tabItem { Label("任务与进度", systemImage: "tablecells") }
                budgetTab.tag(3).tabItem { Label("预算与图表", systemImage: "chart.bar") }
                photoTab.tag(4).tabItem { Label("上传图片识别", systemImage: "photo.on.rectangle.angled") }
            }
            .frame(minHeight: 560)
            if !toast.isEmpty {
                HStack {
                    Text(toast).font(.system(size: 11)).foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(AppColor.blue)
            }
        }
        .frame(minWidth: 1180, minHeight: 740)
        .onChange(of: doc) { _, _ in Store.save(doc) }
        .alert("图片识别完成", isPresented: $showOCRAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text(ocrReport)
        }
    }

    // MARK: 顶部工具栏

    private var toolbar: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("一页纸项目管理 · OPPM Studio").font(.system(size: 15, weight: .bold))
                Text("录入或上传图片 → 自动生成图表 → 导出图片").font(.system(size: 10)).foregroundColor(.secondary)
            }
            Spacer()
            HStack(spacing: 6) {
                Text("进度 \(Int(doc.progress * 100))%")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(AppColor.blue.opacity(0.12)).foregroundColor(AppColor.blue).cornerRadius(12)
                Text("预算 \(String(format: "%.1f", doc.budgetDelta))")
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(AppColor.level[ProjectDoc.budgetLevel(budget: doc.totalBudget, spent: doc.totalSpent)].opacity(0.14))
                    .foregroundColor(AppColor.level[ProjectDoc.budgetLevel(budget: doc.totalBudget, spent: doc.totalSpent)])
                    .cornerRadius(12)
            }
            Menu("导出") {
                Button("导出一页纸高清 PNG") { exportOnePagePNG() }
                Button("导出全部图表 PNG") { exportChartsPNG() }
                Button("导出 PDF") { exportPDF() }
                Divider()
                Button("导出明细 CSV（Excel 可打开）") { exportCSV() }
                Button("保存工程文件 JSON") { exportJSON() }
                Button("打开工程文件 JSON") { importJSON() }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(AppColor.blue)
            .foregroundColor(.white)
            .cornerRadius(6)

            Menu("模板") {
                Button("载入演示项目") { doc = .demo(); notify("已载入演示项目") }
                Button("清空为空白模板") { doc = .blank(); notify("已清空为空白模板") }
            }
            .menuStyle(.borderlessButton).fixedSize()
        }
        .padding(.horizontal, 14).padding(.vertical, 8)
        .background(Color.gray.opacity(0.06))
    }

    // MARK: 1. 一页纸总览

    private var overviewTab: some View {
        VStack(spacing: 0) {
            HStack {
                Text("下面是实时生成的一页纸看板，改动任意数据都会自动更新。")
                    .font(.system(size: 11)).foregroundColor(.secondary)
                Spacer()
                Text("缩放 \(Int(previewScale * 100))%").font(.system(size: 11)).foregroundColor(.secondary)
                Slider(value: $previewScale, in: 0.5...1.2, step: 0.1).frame(width: 140)
                Button("导出一页纸 PNG") { exportOnePagePNG() }
                Button("导出 PDF") { exportPDF() }
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            Divider()
            ScrollView([.horizontal, .vertical]) {
                OnePageView(doc: doc)
                    .scaleEffect(previewScale)
                    .frame(width: 1140 * previewScale, height: 830 * previewScale)
                    .padding(16)
                    .background(Color.gray.opacity(0.12))
            }
        }
    }

    // MARK: 2. 信息录入

    private var infoTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionCard("① 项目基本信息") {
                    HStack {
                        LabeledField("公司名称", text: $doc.company)
                        LabeledField("项目负责人", text: $doc.manager)
                        LabeledField("项目名称", text: $doc.name)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("项目目标").font(.system(size: 11, weight: .semibold))
                        TextEditor(text: $doc.objective)
                            .font(.system(size: 12))
                            .frame(height: 62)
                            .padding(6)
                            .background(Color.gray.opacity(0.06)).cornerRadius(5)
                    }
                    HStack {
                        Button("上传公司 Logo 图片") {
                            if let url = pickFile(allowed: [.image]) {
                                if let data = try? Data(contentsOf: url) {
                                    doc.logo = PhotoAsset(name: url.lastPathComponent, isLogo: true, data: data)
                                    notify("Logo 已更新")
                                }
                            }
                        }
                        if doc.logo != nil { Button("移除 Logo") { doc.logo = nil } }
                        Spacer()
                    }
                }

                SectionCard("② 四个子目标（用于任务对齐）") {
                    HStack(spacing: 8) {
                        ForEach(0..<4, id: \.self) { i in
                            LabeledField("目标 \(i + 1)", text: $doc.goals[i].title)
                        }
                    }
                }

                SectionCard("③ 项目组成员（5 位）") {
                    HStack(spacing: 8) {
                        ForEach(0..<5, id: \.self) { i in
                            LabeledField("成员 \(i + 1)", text: $doc.members[i])
                        }
                    }
                }

                SectionCard("④ 12 个报告期日期") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
                        ForEach(0..<doc.phases.count, id: \.self) { i in
                            VStack(alignment: .leading, spacing: 2) {
                                Text("期 \(i + 1)").font(.system(size: 10)).foregroundColor(.secondary)
                                DatePicker("", selection: $doc.phases[i].date, displayedComponents: .date)
                                    .labelsHidden()
                            }
                        }
                    }
                }

                SectionCard("⑤ 汇总与预测（4 行）") {
                    ForEach(0..<4, id: \.self) { i in
                        HStack {
                            Text("\(i + 1)").font(.system(size: 11)).foregroundColor(.secondary).frame(width: 14)
                            TextField("第 \(i + 1) 行摘要 / 风险 / 未来三个月预测", text: $doc.summary[i])
                                .textFieldStyle(.roundedBorder)
                        }
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: 3. 任务与进度

    private var tasksTab: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text("点击圆点可切换状态：○ 计划 → ● 完成 → ▲ 风险 → 空；点击目标列切换对齐。")
                    .font(.system(size: 11)).foregroundColor(.secondary)
                Spacer()
                Button("全部标为计划") {
                    for i in 0..<doc.tasks.count {
                        for j in 0..<doc.tasks[i].cells.count where doc.tasks[i].cells[j] == 0 {
                            doc.tasks[i].cells[j] = 1
                        }
                    }
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 8)
            Divider()
            ScrollView([.horizontal, .vertical]) {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        Text("目标对齐").frame(width: 96)
                        Text("序").frame(width: 32)
                        Text("主要任务（可直接输入）").frame(width: 270)
                        Text("12 个报告期（点击圆点切换）").frame(width: 432)
                        Text("责任人").frame(width: 74)
                        Text("定性").frame(width: 76)
                    }
                    .font(.system(size: 10, weight: .bold))
                    .frame(height: 30)
                    .background(AppColor.header)
                    ForEach(Array(doc.tasks.indices), id: \.self) { idx in
                        taskEditorRow(idx)
                    }
                }
                .padding(12)
            }
        }
    }

    private func taskEditorRow(_ idx: Int) -> some View {
        let isQual = idx >= 20
        return HStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { gi in
                    Button {
                        doc.tasks[idx].goalMarks[gi].toggle()
                    } label: {
                        Text(doc.tasks[idx].goalMarks[gi] ? "●" : "○")
                            .font(.system(size: 13))
                            .foregroundColor(doc.tasks[idx].goalMarks[gi] ? AppColor.blue : .gray.opacity(0.5))
                            .frame(width: 24, height: 26)
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(width: 96)
            Text(doc.tasks[idx].number)
                .font(.system(size: 10, weight: isQual ? .bold : .regular))
                .frame(width: 32, height: 26)
            TextField(isQual ? "定性目标描述" : "任务名称", text: $doc.tasks[idx].title)
                .textFieldStyle(.plain)
                .foregroundColor(AppColor.ink)
                .font(.system(size: 11))
                .padding(.horizontal, 6)
                .frame(width: 270, height: 26)
                .background(Color.white)
                .border(AppColor.divider, width: 0.5)
            HStack(spacing: 0) {
                ForEach(0..<12, id: \.self) { pi in
                    Button {
                        let c = doc.tasks[idx].cells[pi]
                        doc.tasks[idx].cells[pi] = (c + 1) % 4
                    } label: {
                        let c = doc.tasks[idx].cells[pi]
                        Text(c == 2 ? "●" : (c == 1 ? "○" : (c == 3 ? "▲" : "·")))
                            .font(.system(size: 13))
                            .foregroundColor(c == 2 ? AppColor.green : (c == 3 ? AppColor.red : (c == 1 ? AppColor.blue : .gray.opacity(0.35))))
                            .frame(width: 36, height: 26)
                            .background(c == 3 ? AppColor.red.opacity(0.10) : Color.clear)
                    }
                    .buttonStyle(.plain)
                    .border(AppColor.divider, width: 0.4)
                }
            }
            TextField("A/B/C", text: $doc.tasks[idx].owner)
                .textFieldStyle(.plain)
                .font(.system(size: 11))
                .multilineTextAlignment(.center)
                .frame(width: 74, height: 26)
                .border(AppColor.divider, width: 0.5)
            if isQual {
                HStack(spacing: 4) {
                    ForEach(1...3, id: \.self) { lv in
                        Button {
                            doc.tasks[idx].qualitativeLevel = (doc.tasks[idx].qualitativeLevel == lv) ? 0 : lv
                        } label: {
                            Circle().fill(doc.tasks[idx].qualitativeLevel == lv ? AppColor.level[lv] : Color.gray.opacity(0.25))
                                .frame(width: 12, height: 12)
                        }
                        .buttonStyle(.plain)
                    }
                    Text("红黄绿").font(.system(size: 9)).foregroundColor(.secondary)
                }
                .frame(width: 76)
            } else {
                Text("").frame(width: 76)
            }
        }
        .frame(height: 28)
        .background(isQual ? Color.gray.opacity(0.05) : Color.white)
        .border(AppColor.divider, width: 0.3)
    }

    // MARK: 4. 预算与图表

    private var budgetTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 14) {
                    SectionCard("预算表（单位：百万，可增删改）") {
                        HStack {
                            Text("类别").frame(width: 70)
                            Text("原预算").frame(width: 78)
                            Text("已花费").frame(width: 78)
                            Text("状态").frame(width: 80)
                            Spacer()
                        }
                        .font(.system(size: 10, weight: .bold))
                        ForEach(0..<doc.budgets.count, id: \.self) { i in
                            HStack {
                                TextField("类别", text: $doc.budgets[i].label)
                                    .textFieldStyle(.roundedBorder).frame(width: 70)
                                TextField("0", value: $doc.budgets[i].budget, formatter: numFormatter)
                                    .textFieldStyle(.roundedBorder).frame(width: 78)
                                TextField("0", value: $doc.budgets[i].spent, formatter: numFormatter)
                                    .textFieldStyle(.roundedBorder).frame(width: 78)
                                let lv = ProjectDoc.budgetLevel(budget: doc.budgets[i].budget, spent: doc.budgets[i].spent)
                                Text(["", "预算内", "轻微超支", "超支预警"][lv])
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(AppColor.level[lv]).frame(width: 80)
                                Button("删") { doc.budgets.remove(at: i) }.buttonStyle(.borderless)
                                Spacer()
                            }
                        }
                        HStack {
                            Button("+ 添加类别") {
                                doc.budgets.append(BudgetRow(label: "新类别", budget: 0, spent: 0))
                            }
                            Spacer()
                            Text("合计原预算 \(String(format: "%.1f", doc.totalBudget)) · 已花费 \(String(format: "%.1f", doc.totalSpent))")
                                .font(.system(size: 11, weight: .semibold))
                        }
                    }
                    .frame(width: 460)
                    SectionCard("完成情况") {
                        HStack(spacing: 18) {
                            ProgressRing(progress: doc.progress, done: doc.doneCells, plan: doc.planCells, size: 130)
                            VStack(alignment: .leading, spacing: 6) {
                                Text("主要任务 \(doc.mainTasks.count) 项，全部完成 \(doc.taskDoneCount) 项")
                                Text("计划点 \(doc.planCells) · 完成点 \(doc.doneCells) · 风险点 \(doc.riskCells)")
                                Text("预算偏差 \(String(format: "%.1f", doc.budgetDelta))（\(String(format: "%.1f", doc.budgetDeltaRatio * 100))%）")
                                Button("导出图表 PNG") { exportChartsPNG() }
                            }
                            .font(.system(size: 11))
                            Spacer()
                        }
                    }
                }
                HStack(alignment: .top, spacing: 14) {
                    SectionCard("12 期进度趋势") { PhaseBarChart(doc: doc, height: 190) }.frame(width: 370)
                    SectionCard("预算对比") { BudgetBarChart(doc: doc) }.frame(width: 370)
                    SectionCard("健康度与责任人") {
                        StatusStrip(doc: doc)
                        Divider().padding(.vertical, 8)
                        OwnerLoadChart(doc: doc)
                    }
                }
            }
            .padding(14)
        }
    }

    private var numFormatter: NumberFormatter {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.maximumFractionDigits = 2
        return f
    }

    // MARK: 5. 上传图片识别

    private var photoTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                SectionCard("上传图片 → 自动识别文字并生成图表") {
                    Text("支持现场照片、进度表截图、手写清单、报表图片。系统使用 Mac 自带中文识别引擎，不联网、不上传。识别出的任务编号、百分比、日期、预算会自动填入项目并刷新全部图表。")
                        .font(.system(size: 11)).foregroundColor(.secondary)
                    HStack {
                        Button("选择图片…") { handleImages(pickImages()) }
                            .buttonStyle(.borderedProminent)
                        Text("也可以把图片直接拖到下方区域")
                            .font(.system(size: 11)).foregroundColor(.secondary)
                        Spacer()
                    }
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color.blue.opacity(0.05))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.blue.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6])))
                            .frame(height: 110)
                        Text("拖入图片到此（支持多张 PNG / JPG / HEIC）")
                            .font(.system(size: 12)).foregroundColor(.secondary)
                    }
                    .onDrop(of: [.fileURL], isTargeted: nil) { providers in
                        loadDropped(providers)
                        return true
                    }
                }
                if !doc.photos.isEmpty {
                    SectionCard("已上传图片（\(doc.photos.count) 张，第一张显示在一页纸右下角）") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                            ForEach(doc.photos) { p in
                                VStack(alignment: .leading, spacing: 4) {
                                    if let img = p.image {
                                        Image(nsImage: img).resizable().scaledToFit()
                                            .frame(height: 100).cornerRadius(5)
                                            .background(Color.gray.opacity(0.08))
                                    }
                                    Text(p.name).font(.system(size: 10)).lineLimit(1)
                                    Text(p.ocrText.isEmpty ? "未识别" : "已识别 \(p.ocrText.count) 字")
                                        .font(.system(size: 9)).foregroundColor(.secondary)
                                    HStack {
                                        Button("设为Logo") {
                                            doc.logo = p
                                            notify("已设为公司 Logo")
                                        }.buttonStyle(.borderless).font(.system(size: 10))
                                        Spacer()
                                        Button("删") { doc.photos.removeAll { $0.id == p.id } }
                                            .buttonStyle(.borderless).font(.system(size: 10)).foregroundColor(.red)
                                    }
                                }
                                .padding(6).border(AppColor.divider, width: 0.5)
                            }
                        }
                    }
                }
                if !ocrReport.isEmpty {
                    SectionCard("最近一次识别结果") {
                        ScrollView {
                            Text(ocrReport).font(.system(size: 11)).textSelection(.enabled)
                        }.frame(maxHeight: 220)
                    }
                }
            }
            .padding(14)
        }
    }

    // MARK: 通用组件

    private struct SectionCard<Content: View>: View {
        let title: String
        let content: Content
        init(_ title: String, @ViewBuilder content: () -> Content) {
            self.title = title
            self.content = content()
        }
        var body: some View {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.system(size: 12, weight: .bold))
                content
            }
            .padding(12)
            .background(Color.white)
            .cornerRadius(7)
            .overlay(RoundedRectangle(cornerRadius: 7).stroke(AppColor.divider, lineWidth: 0.8))
        }
    }

    private struct LabeledField: View {
        let label: String
        @Binding var text: String
        init(_ label: String, text: Binding<String>) {
            self.label = label
            self._text = text
        }
        var body: some View {
            VStack(alignment: .leading, spacing: 3) {
                Text(label).font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary)
                TextField(label, text: $text).textFieldStyle(.roundedBorder)
            }
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: 文件与图片处理

    private func pickFile(allowed: [UTType]) -> URL? {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.canChooseDirectories = false
        p.allowsMultipleSelection = false
        p.allowedContentTypes = allowed
        return p.runModal() == .OK ? p.url : nil
    }

    private func pickImages() -> [URL] {
        let p = NSOpenPanel()
        p.canChooseFiles = true
        p.canChooseDirectories = false
        p.allowsMultipleSelection = true
        p.allowedContentTypes = [.image]
        return p.runModal() == .OK ? p.urls : []
    }

    private func loadDropped(_ providers: [NSItemProvider]) {
        var urls: [URL] = []
        let group = DispatchGroup()
        for prov in providers {
            group.enter()
            prov.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    urls.append(url)
                } else if let url = item as? URL {
                    urls.append(url)
                }
                group.leave()
            }
        }
        group.notify(queue: .main) { handleImages(urls) }
    }

    private func handleImages(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        var appliedLines: [String] = []
        for url in urls {
            guard let data = try? Data(contentsOf: url) else { continue }
            let text = OCRService.recognize(data: data)
            let res = OCRService.apply(text: text, to: doc)
            doc = res.doc
            doc.photos.append(PhotoAsset(name: url.lastPathComponent, data: data, ocrText: text))
            appliedLines.append("【\(url.lastPathComponent)】\n" + (text.isEmpty ? "（未识别到文字，图片已保存）" : text))
            if !res.applied.isEmpty { appliedLines.append("已自动填入：" + res.applied.joined(separator: "、")) }
        }
        ocrReport = appliedLines.joined(separator: "\n\n")
        showOCRAlert = true
        notify("图片已识别，图表已自动刷新")
    }

    // MARK: 导出与导入

    private func exportOnePagePNG() {
        guard let data = ExportService.renderPNG(OnePageView(doc: doc, forExport: true), scale: 2) else {
            notify("导出失败"); return
        }
        let name = "一页纸项目管理-\(doc.name.isEmpty ? "项目" : doc.name).png"
        if let url = ExportService.savePNG(data, named: name) {
            ExportService.open(url)
            notify("已导出到「下载」：\(name)")
        }
    }

    private func exportChartsPNG() {
        let view = VStack(alignment: .leading, spacing: 16) {
            Text("\(doc.name.isEmpty ? "项目" : doc.name) · 自动图表").font(.system(size: 18, weight: .bold))
            HStack(alignment: .top, spacing: 16) {
                ProgressRing(progress: doc.progress, done: doc.doneCells, plan: doc.planCells, size: 140)
                StatusStrip(doc: doc).frame(width: 250)
                OwnerLoadChart(doc: doc).frame(width: 220)
            }
            PhaseBarChart(doc: doc, height: 200)
            BudgetBarChart(doc: doc)
        }
        .padding(20).frame(width: 780).background(Color.white)
        guard let data = ExportService.renderPNG(view, scale: 2) else { notify("导出失败"); return }
        let name = "项目图表-\(doc.name.isEmpty ? "项目" : doc.name).png"
        if let url = ExportService.savePNG(data, named: name) {
            ExportService.open(url)
            notify("已导出到「下载」：\(name)")
        }
    }

    private func exportPDF() {
        guard let data = ExportService.renderPNG(OnePageView(doc: doc, forExport: true), scale: 2),
              let url = ExportService.savePDF(from: data, named: "一页纸项目管理.pdf") else {
            notify("PDF 导出失败"); return
        }
        ExportService.open(url)
        notify("已导出 PDF 到「下载」")
    }

    private func exportCSV() {
        if let url = ExportService.saveCSV(doc, named: "一页纸项目管理-明细.csv") {
            ExportService.open(url)
            notify("已导出 CSV 到「下载」")
        }
    }

    private func exportJSON() {
        if let url = ExportService.saveJSON(doc, named: "一页纸项目管理-工程.json") {
            ExportService.open(url)
            notify("已保存工程文件到「下载」")
        }
    }

    private func importJSON() {
        guard let url = pickFile(allowed: [.json]) else { return }
        guard let data = try? Data(contentsOf: url),
              let loaded = try? JSONDecoder().decode(ProjectDoc.self, from: data) else {
            notify("工程文件读取失败"); return
        }
        doc = loaded
        notify("工程已载入")
    }

    private func notify(_ s: String) {
        toast = s
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if toast == s { toast = "" }
        }
    }
}
