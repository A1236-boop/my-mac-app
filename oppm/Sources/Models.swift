import Foundation
import SwiftUI

// MARK: - 数据模型（对应标准 OPPM「一页纸项目管理」模板）

struct GoalItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String = ""
}

struct TaskRow: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var number: String          // 1...20 为主要任务；A...E 为定性/主观目标
    var title: String = ""
    var isQualitative: Bool = false
    var goalMarks: [Bool] = Array(repeating: false, count: 4)   // 目标对齐点
    var cells: [Int] = Array(repeating: 0, count: 12)           // 0空 1计划○ 2完成● 3风险!
    var owner: String = ""                                      // A/B/C 负责人优先级
    var qualitativeLevel: Int = 0                                // 0未评 1绿 2黄 3红
}

struct BudgetRow: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var label: String
    var budget: Double
    var spent: Double
}

struct PhaseItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var date: Date
}

struct PhotoAsset: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var isLogo: Bool = false
    var data: Data
    var ocrText: String = ""
    var createdAt: Date = Date()

    var image: NSImage? {
        NSImage(data: data)
    }
}

struct ProjectDoc: Codable, Equatable {
    var company: String = "公司名称"
    var manager: String = ""
    var name: String = ""
    var objective: String = ""
    var createdAt: Date = Date()
    var goals: [GoalItem] = Array(repeating: GoalItem(), count: 4)
    var tasks: [TaskRow] = []
    var phases: [PhaseItem] = []
    var members: [String] = Array(repeating: "负责人名", count: 5)
    var summary: [String] = ["", "", "", ""]
    var budgets: [BudgetRow] = [
        BudgetRow(label: "其它", budget: 50, spent: 15),
        BudgetRow(label: "费用", budget: 30, spent: 22),
        BudgetRow(label: "资本", budget: 100, spent: 130)
    ]
    var photos: [PhotoAsset] = []
    var logo: PhotoAsset?

    // MARK: 统计口径（由填报表自动计算，不编造业务结论）

    var mainTasks: [TaskRow] { Array(tasks.prefix(20)) }
    var qualitativeTasks: [TaskRow] { Array(tasks.dropFirst(20).prefix(5)) }

    var planCells: Int {
        tasks.reduce(0) { $0 + $1.cells.filter { $0 >= 1 }.count }
    }
    var doneCells: Int {
        tasks.reduce(0) { $0 + $1.cells.filter { $0 == 2 }.count }
    }
    var riskCells: Int {
        tasks.reduce(0) { $0 + $1.cells.filter { $0 == 3 }.count }
    }
    var progress: Double {
        planCells > 0 ? Double(doneCells) / Double(planCells) : 0
    }
    var taskDoneCount: Int {
        mainTasks.filter { t in
            let plan = t.cells.filter { $0 >= 1 }.count
            return plan > 0 && t.cells.filter { $0 == 2 }.count == plan
        }.count
    }

    func phaseStats(_ index: Int) -> (plan: Int, done: Int, risk: Int) {
        var plan = 0, done = 0, risk = 0
        for t in tasks where index < t.cells.count {
            let c = t.cells[index]
            if c >= 1 { plan += 1 }
            if c == 2 { done += 1 }
            if c == 3 { risk += 1 }
        }
        return (plan, done, risk)
    }

    var totalBudget: Double { budgets.reduce(0) { $0 + $1.budget } }
    var totalSpent: Double { budgets.reduce(0) { $0 + $1.spent } }
    var budgetDelta: Double { totalSpent - totalBudget }
    var budgetDeltaRatio: Double { totalBudget > 0 ? budgetDelta / totalBudget : 0 }

    /// OPPM 绿/黄/红预算口径：不超支=绿，超支≤10%=黄，>10%=红
    static func budgetLevel(budget: Double, spent: Double) -> Int {
        guard budget > 0 else { return spent > 0 ? 3 : 1 }
        let r = (spent - budget) / budget
        if r <= 0 { return 1 }
        if r <= 0.10 { return 2 }
        return 3
    }

    var riskLevel: Int {
        if riskCells > 0 || budgetDeltaRatio > 0.10 { return 3 }
        if progress < 0.5 || budgetDeltaRatio > 0 { return 2 }
        return 1
    }

    // MARK: 空白模板 / 演示数据

    static func blank() -> ProjectDoc {
        var d = ProjectDoc()
        d.name = ""
        d.manager = ""
        d.objective = ""
        d.createdAt = Date()
        d.tasks = (1...20).map { TaskRow(number: String($0)) }
            + ["A", "B", "C", "D", "E"].map { TaskRow(number: $0, isQualitative: true) }
        d.phases = (0..<12).map { _ in PhaseItem(date: Date()) }
        return d
    }

    static func demo() -> ProjectDoc {
        var d = ProjectDoc.blank()
        d.company = "示例科技有限公司"
        d.manager = "张明"
        d.name = "智能仓储一期建设项目"
        d.objective = "在 12 个报告期内完成系统上线、设备联调与验收，预算受控、质量达标"
        d.goals = [
            GoalItem(title: "按期交付"),
            GoalItem(title: "预算受控"),
            GoalItem(title: "质量达标"),
            GoalItem(title: "客户满意")
        ]
        d.members = ["张明", "李华", "王芳", "赵强", "陈静"]

        let titles = [
            "项目启动与需求确认", "现状调研与流程梳理", "总体方案设计评审",
            "设备选型与采购下单", "核心系统安装部署", "基础数据整理导入",
            "接口开发与联调测试", "仓位规划与标签打印", "现场设备到货验收",
            "软硬件集成压力测试", "关键用户培训", "试运行与问题整改",
            "安全与权限审计", "性能调优与容量评估", "用户验收测试(UAT)",
            "操作手册与制度归档", "正式切换上线", "上线后一周值守",
            "项目竣工决算", "结项复盘与移交"
        ]
        for i in 0..<20 {
            d.tasks[i].title = titles[i]
            // 目标对齐：按任务特征关联 2~3 个子目标
            d.tasks[i].goalMarks = [
                i % 3 != 2,
                i == 3 || i == 8 || i == 18 || i == 19,
                i % 4 == 0 || i == 9 || i == 14,
                i == 10 || i == 11 || i == 16 || i == 17
            ]
            // 12 期点阵演示：前段已完成●，中段计划○，个别风险!
            var cells = Array(repeating: 0, count: 12)
            let start = i / 3
            let end = min(11, start + 3 + (i % 3))
            for p in start...end {
                if p <= 6 { cells[p] = 2 }
                else if i == 13 && p == 8 { cells[p] = 3 }
                else { cells[p] = 1 }
            }
            d.tasks[i].cells = cells
            d.tasks[i].owner = ["A", "B", "C", "A", "B"][i % 5]
        }

        let qual = ["建筑完工", "系统上线", "验收通过", "用户培训完成", "文档移交完成"]
        let qualLevel = [2, 2, 2, 1, 1]
        for i in 0..<5 {
            d.tasks[20 + i].title = qual[i]
            d.tasks[20 + i].qualitativeLevel = qualLevel[i]
            d.tasks[20 + i].owner = ["A", "A", "A", "B", "C"][i]
        }

        let base = Calendar.current.startOfDay(for: Date())
        d.phases = (0..<12).map { i in
            PhaseItem(date: Calendar.current.date(byAdding: .month, value: i - 3, to: base) ?? base)
        }
        d.summary = [
            "本期完成核心部署与接口联调，整体进度符合计划。",
            "资本类支出略超预算，需在下一报告期控制采购变更。",
            "风险：设备到货周期波动，已与供应商确认备货。",
            "未来三个月预测：完成 UAT 与上线切换，预算偏差可收敛至 5% 以内。"
        ]
        return d
    }
}

// MARK: - 本地持久化

enum Store {
    static var dir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let d = base.appendingPathComponent("一页纸项目管理", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static var file: URL { dir.appendingPathComponent("project.json") }

    static func load() -> ProjectDoc {
        guard let data = try? Data(contentsOf: file),
              let doc = try? JSONDecoder().decode(ProjectDoc.self, from: data) else {
            return .demo()
        }
        return doc
    }
    static func save(_ doc: ProjectDoc) {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted]
        if let data = try? enc.encode(doc) {
            try? data.write(to: file, options: .atomic)
        }
    }
}

// MARK: - 颜色常量

enum AppColor {
    static let header = Color(red: 0.859, green: 0.933, blue: 0.957)   // FFDBEEF4
    static let divider = Color(red: 0.75, green: 0.75, blue: 0.75)     // FFC0C0C0
    static let ink = Color(red: 0.13, green: 0.16, blue: 0.20)
    static let green = Color(red: 0.13, green: 0.60, blue: 0.36)
    static let yellow = Color(red: 0.93, green: 0.68, blue: 0.13)
    static let red = Color(red: 0.84, green: 0.25, blue: 0.25)
    static let blue = Color(red: 0.16, green: 0.40, blue: 0.68)
    static let level: [Color] = [.gray, .green, .yellow, .red]

    static func ns(_ c: Color) -> NSColor {
        switch c {
        case AppColor.green: return NSColor(red: 0.13, green: 0.60, blue: 0.36, alpha: 1)
        case AppColor.yellow: return NSColor(red: 0.93, green: 0.68, blue: 0.13, alpha: 1)
        case AppColor.red: return NSColor(red: 0.84, green: 0.25, blue: 0.25, alpha: 1)
        default: return NSColor(red: 0.16, green: 0.40, blue: 0.68, alpha: 1)
        }
    }
}
