import SwiftUI

// MARK: - 自动图表（全部由录入数据实时计算，支持高清导出）

struct ProgressRing: View {
    let progress: Double
    let done: Int
    let plan: Int
    var size: CGFloat = 128

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.18), lineWidth: 13)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(progress, 0), 1)))
                .stroke(progress >= 0.8 ? AppColor.green : (progress >= 0.4 ? AppColor.blue : AppColor.yellow),
                        style: StrokeStyle(lineWidth: 13, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.3), value: progress)
            VStack(spacing: 2) {
                Text("\(Int(progress * 100))%")
                    .font(.system(size: size * 0.24, weight: .bold, design: .rounded))
                    .foregroundColor(AppColor.ink)
                Text("\(done)/\(plan) 点")
                    .font(.system(size: size * 0.10))
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: size, height: size)
    }
}

struct PhaseBarChart: View {
    let doc: ProjectDoc
    var height: CGFloat = 150

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("各报告期进度趋势").font(.system(size: 13, weight: .semibold))
                Spacer()
                HStack(spacing: 12) {
                    Label("计划", systemImage: "circle").font(.system(size: 10)).foregroundColor(.secondary)
                    Label("完成", systemImage: "circle.fill").font(.system(size: 10)).foregroundColor(AppColor.blue)
                    Label("风险", systemImage: "exclamationmark.circle.fill").font(.system(size: 10)).foregroundColor(AppColor.red)
                }
            }
            GeometryReader { g in
                let n = max(1, doc.phases.count)
                let stats = (0..<n).map { doc.phaseStats($0) }
                let maxV = max(1, stats.map { max($0.plan, $0.done) }.max() ?? 1)
                let slot = g.size.width / CGFloat(n)
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(0..<n, id: \.self) { i in
                        let s = stats[i]
                        VStack(spacing: 3) {
                            ZStack(alignment: .bottom) {
                                // 计划（浅底）
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(Color.blue.opacity(0.16))
                                    .frame(height: max(2, CGFloat(s.plan) / CGFloat(maxV) * (height - 34)))
                                // 完成（实心）
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(AppColor.blue)
                                    .frame(height: max(0, CGFloat(s.done) / CGFloat(maxV) * (height - 34)))
                                if s.risk > 0 {
                                    Circle().fill(AppColor.red).frame(width: 6, height: 6)
                                        .offset(y: -CGFloat(s.plan) / CGFloat(maxV) * (height - 34) - 4)
                                }
                            }
                            .frame(height: height - 34, alignment: .bottom)
                            Text("\(i + 1)").font(.system(size: 9)).foregroundColor(.secondary)
                        }
                        .frame(width: slot)
                    }
                }
            }
            .frame(height: height)
        }
    }
}

struct BudgetBarChart: View {
    let doc: ProjectDoc
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("预算对比（原预算 vs 已花费）").font(.system(size: 13, weight: .semibold))
                Spacer()
                Text("偏差 \(doc.budgetDelta >= 0 ? "+" : "")\(String(format: "%.1f", doc.budgetDelta)) · \(String(format: "%.1f", doc.budgetDeltaRatio * 100))%")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(AppColor.level[ProjectDoc.budgetLevel(budget: doc.totalBudget, spent: doc.totalSpent)])
            }
            let maxV = max(1, doc.budgets.map { max($0.budget, $0.spent) }.max() ?? 1)
            ForEach(doc.budgets) { row in
                let level = ProjectDoc.budgetLevel(budget: row.budget, spent: row.spent)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(row.label).font(.system(size: 11, weight: .medium)).frame(width: 44, alignment: .leading)
                        Spacer()
                        Text("\(String(format: "%.1f", row.budget)) / \(String(format: "%.1f", row.spent))")
                            .font(.system(size: 10).monospacedDigit()).foregroundColor(.secondary)
                    }
                    GeometryReader { g in
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(Color.gray.opacity(0.28))
                                .frame(width: g.size.width * CGFloat(row.budget / maxV), height: 9)
                            RoundedRectangle(cornerRadius: 3)
                                .fill(AppColor.level[level])
                                .frame(width: g.size.width * CGFloat(row.spent / maxV), height: 9)
                        }
                    }
                    .frame(height: 21)
                }
            }
            HStack(spacing: 14) {
                ForEach([(1, "预算内"), (2, "轻微超支"), (3, "超支预警")], id: \.0) { lv, name in
                    HStack(spacing: 4) {
                        Circle().fill(AppColor.level[lv]).frame(width: 7, height: 7)
                        Text(name).font(.system(size: 10)).foregroundColor(.secondary)
                    }
                }
            }
        }
    }
}

struct StatusStrip: View {
    let doc: ProjectDoc
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("项目健康度").font(.system(size: 13, weight: .semibold))
            let total = max(1, doc.planCells)
            let green = max(0, doc.doneCells - doc.riskCells)
            let yellow = max(0, total - doc.doneCells - doc.riskCells)
            let red = doc.riskCells
            GeometryReader { g in
                HStack(spacing: 2) {
                    Rectangle().fill(AppColor.green).frame(width: g.size.width * CGFloat(green) / CGFloat(total))
                    Rectangle().fill(AppColor.yellow).frame(width: g.size.width * CGFloat(yellow) / CGFloat(total))
                    Rectangle().fill(AppColor.red).frame(width: g.size.width * CGFloat(red) / CGFloat(total))
                }
                .clipShape(RoundedRectangle(cornerRadius: 5))
            }
            .frame(height: 12)
            HStack(spacing: 14) {
                Text("正常 \(green)").font(.system(size: 10)).foregroundColor(AppColor.green)
                Text("计划中 \(yellow)").font(.system(size: 10)).foregroundColor(AppColor.yellow)
                Text("风险 \(red)").font(.system(size: 10)).foregroundColor(AppColor.red)
                Spacer()
                Text(doc.riskLevel == 1 ? "● 绿 · 顺利" : (doc.riskLevel == 2 ? "● 黄 · 关注" : "● 红 · 需干预"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(AppColor.level[doc.riskLevel])
            }
        }
    }
}

struct OwnerLoadChart: View {
    let doc: ProjectDoc
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("责任人负载（主要任务）").font(.system(size: 13, weight: .semibold))
            let groups = ["A", "B", "C"].map { code in
                (code, doc.mainTasks.filter { $0.owner.uppercased() == code }.count)
            }
            let maxV = max(1, groups.map { $0.1 }.max() ?? 1)
            ForEach(groups, id: \.0) { code, cnt in
                HStack(spacing: 8) {
                    Text(code).font(.system(size: 11, weight: .bold)).frame(width: 16)
                    GeometryReader { g in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(AppColor.blue.opacity(0.75))
                            .frame(width: max(2, g.size.width * CGFloat(cnt) / CGFloat(maxV)), height: 10)
                    }
                    .frame(height: 10)
                    Text("\(cnt) 项").font(.system(size: 10).monospacedDigit()).foregroundColor(.secondary).frame(width: 32)
                }
            }
        }
    }
}
