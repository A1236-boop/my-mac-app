import SwiftUI

/// 一页纸总览视图：复刻 OPPM 模板版式，并把录入数据自动汇成图表
struct OnePageView: View {
    let doc: ProjectDoc
    var forExport: Bool = false

    private let matrixWidth: CGFloat = 792
    private let sideWidth: CGFloat = 328
    private let rowH: CGFloat = 18

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            HStack(alignment: .top, spacing: 10) {
                matrix
                sideCharts
            }
            .padding(.horizontal, 10)
            HStack(alignment: .top, spacing: 10) {
                bottomLeft
                bottomMiddle
                bottomRight
            }
            .padding([.horizontal, .bottom], 10)
        }
        .frame(width: 1140)
        .background(Color.white)
        .foregroundColor(AppColor.ink)
        .font(.system(size: 10))
    }

    // MARK: 页眉

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(doc.company.isEmpty ? "公司名称" : doc.company)
                    .font(.system(size: 15, weight: .bold))
                Spacer()
                if let logo = doc.logo, let img = logo.image {
                    Image(nsImage: img).resizable().scaledToFit().frame(height: 34)
                }
            }
            HStack(spacing: 14) {
                HStack(spacing: 4) {
                    Text("项目负责人：").font(.system(size: 12, weight: .bold))
                    Text(doc.manager.isEmpty ? "____" : doc.manager).font(.system(size: 12, weight: .semibold))
                }
                HStack(spacing: 4) {
                    Text("项目名称：").font(.system(size: 12, weight: .bold))
                    Text(doc.name.isEmpty ? "____" : doc.name).font(.system(size: 12, weight: .semibold))
                }
                Spacer()
                Text(formattedToday).font(.system(size: 10, weight: .semibold)).foregroundColor(AppColor.ink)
            }
            HStack(alignment: .top, spacing: 6) {
                Text("项目目标：").font(.system(size: 11, weight: .bold)).frame(width: 62, alignment: .trailing)
                Text(doc.objective.isEmpty ? "（请在「信息录入」填写项目目标）" : doc.objective)
                    .font(.system(size: 11, weight: .medium))
                    .lineLimit(2)
                Spacer()
            }
            .padding(.vertical, 3)
            .frame(minHeight: 36)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppColor.header)
        .overlay(Rectangle().fill(AppColor.divider).frame(height: 1), alignment: .bottom)
    }

    private var formattedToday: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy年M月d日"
        return f.string(from: doc.createdAt)
    }

    // MARK: 主矩阵

    private var matrix: some View {
        VStack(spacing: 0) {
            // 表头（目标列逐字竖排，保证 4 个汉字完整可读，不再旋转裁切）
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { gi in
                        verticalGoalCell(doc.goals[gi].title.isEmpty ? "目标\(gi + 1)" : doc.goals[gi].title)
                    }
                }
                .frame(width: 84, height: 46)
                Text("序").frame(width: 24, height: 46).background(AppColor.header).border(AppColor.divider, width: 0.5)
                Text("主要任务").frame(width: 216, height: 46).background(AppColor.header).border(AppColor.divider, width: 0.5)
                Text("项目完成日期（12 个报告期）").frame(width: 408, height: 46).background(AppColor.header).border(AppColor.divider, width: 0.5)
                Text("责任人").frame(width: 60, height: 46).background(AppColor.header).border(AppColor.divider, width: 0.5)
            }
            .font(.system(size: 9.5, weight: .bold))
            // 数据行
            ForEach(Array(doc.tasks.enumerated()), id: \.element.id) { idx, row in
                HStack(spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(0..<4, id: \.self) { gi in
                            Text(row.goalMarks[gi] ? "●" : "")
                                .font(.system(size: 9))
                                .foregroundColor(AppColor.blue)
                                .frame(width: 21, height: rowH)
                                .border(AppColor.divider, width: 0.4)
                        }
                    }
                    Text(row.number)
                        .frame(width: 24, height: rowH)
                        .font(.system(size: 9, weight: row.isQualitative ? .bold : .regular))
                        .border(AppColor.divider, width: 0.4)
                    HStack {
                        Text(row.title).font(.system(size: 9.5)).lineLimit(1)
                        Spacer(minLength: 0)
                        if row.isQualitative && row.qualitativeLevel > 0 {
                            Circle().fill(AppColor.level[row.qualitativeLevel]).frame(width: 8, height: 8)
                        }
                    }
                    .padding(.horizontal, 4)
                    .frame(width: 216, height: rowH)
                    .border(AppColor.divider, width: 0.4)
                    HStack(spacing: 0) {
                        ForEach(0..<12, id: \.self) { pi in
                            let c = row.cells[pi]
                            Text(c == 2 ? "●" : (c == 1 ? "○" : (c == 3 ? "▲" : "")))
                                .font(.system(size: c == 2 ? 10 : 9))
                                .foregroundColor(c == 2 ? AppColor.green : (c == 3 ? AppColor.red : AppColor.blue))
                                .frame(width: 34, height: rowH)
                                .background(c == 3 ? AppColor.red.opacity(0.10) : Color.clear)
                                .border(AppColor.divider, width: 0.4)
                        }
                    }
                    Text(row.owner)
                        .font(.system(size: 9, weight: .semibold))
                        .frame(width: 60, height: rowH)
                        .border(AppColor.divider, width: 0.4)
                }
                .background(idx >= 20 ? Color.gray.opacity(0.05) : Color.white)
            }
            // 日期带
            HStack(spacing: 0) {
                Text("报告期 →")
                    .font(.system(size: 8.5, weight: .semibold))
                    .frame(width: 108 + 24 + 216, height: 20)
                    .background(AppColor.divider.opacity(0.28))
                    .border(AppColor.divider, width: 0.4)
                ForEach(doc.phases.prefix(12)) { p in
                    Text(shortDate(p.date))
                        .font(.system(size: 7.5))
                        .frame(width: 34, height: 20)
                        .background(AppColor.divider.opacity(0.28))
                        .border(AppColor.divider, width: 0.4)
                }
                Text("成员")
                    .font(.system(size: 8.5, weight: .semibold))
                    .frame(width: 60, height: 20)
                    .background(AppColor.divider.opacity(0.28))
                    .border(AppColor.divider, width: 0.4)
            }
        }
        .frame(width: matrixWidth)
    }

    /// 目标列竖排单元格：逐字自上而下排列，字数多时自动缩小字号，始终完整可见
    private func verticalGoalCell(_ title: String) -> some View {
        let chars = Array(title)
        let size: CGFloat = min(8.5, max(5.5, 40 / CGFloat(max(1, chars.count))))
        return VStack(spacing: 0) {
            ForEach(Array(chars.enumerated()), id: \.offset) { _, ch in
                Text(String(ch))
                    .font(.system(size: size, weight: .semibold))
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(width: 21, height: 46)
        .background(AppColor.header)
        .border(AppColor.divider, width: 0.5)
    }

    private func shortDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "M/d"
        return f.string(from: d)
    }

    // MARK: 右侧自动图表

    private var sideCharts: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                ProgressRing(progress: doc.progress, done: doc.doneCells, plan: doc.planCells, size: 104)
                VStack(alignment: .leading, spacing: 5) {
                    Text("自动统计").font(.system(size: 12, weight: .bold))
                    Text("主要任务：\(doc.mainTasks.count) 项，全完成 \(doc.taskDoneCount) 项")
                    Text("计划点：\(doc.planCells)　完成点：\(doc.doneCells)")
                    Text("风险点：\(doc.riskCells)")
                    Text("预算偏差：\(String(format: "%.1f", doc.budgetDelta)) / \(String(format: "%.1f", doc.budgetDeltaRatio * 100))%")
                        .foregroundColor(AppColor.level[ProjectDoc.budgetLevel(budget: doc.totalBudget, spent: doc.totalSpent)])
                }
                .font(.system(size: 9.5))
                Spacer(minLength: 0)
            }
            .padding(8)
            .background(Color.gray.opacity(0.06))
            .cornerRadius(6)

            StatusStrip(doc: doc)
                .padding(8)
                .background(Color.gray.opacity(0.06))
                .cornerRadius(6)

            BudgetBarChart(doc: doc)
                .padding(8)
                .background(Color.gray.opacity(0.06))
                .cornerRadius(6)

            OwnerLoadChart(doc: doc)
                .padding(8)
                .background(Color.gray.opacity(0.06))
                .cornerRadius(6)
        }
        .frame(width: sideWidth)
    }

    // MARK: 底部三块

    private var bottomLeft: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("项目组成员").font(.system(size: 10, weight: .bold))
                ForEach(doc.members, id: \.self) { m in
                    Text(m.isEmpty ? "—" : m)
                        .font(.system(size: 9))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(AppColor.header)
                        .cornerRadius(3)
                }
            }
            Text("汇总与预测").font(.system(size: 10, weight: .bold))
            VStack(alignment: .leading, spacing: 3) {
                ForEach(0..<4, id: \.self) { i in
                    HStack(alignment: .top, spacing: 4) {
                        Text("\(i + 1).").font(.system(size: 9)).foregroundColor(.secondary)
                        Text(doc.summary[i].isEmpty ? "—" : doc.summary[i])
                            .font(.system(size: 9)).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                }
            }
            .padding(6)
            .border(AppColor.divider, width: 0.6)
        }
        .frame(width: 480, alignment: .leading)
    }

    private var bottomMiddle: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("12 期进度趋势").font(.system(size: 10, weight: .bold))
            PhaseBarChart(doc: doc, height: 118)
        }
        .frame(width: 310, alignment: .leading)
    }

    private var bottomRight: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Matrix 五要素 / 图片").font(.system(size: 10, weight: .bold))
            HStack(spacing: 4) {
                ForEach(["目标", "任务", "时间", "成本", "责任人"], id: \.self) { t in
                    Text(t).font(.system(size: 8.5, weight: .semibold))
                        .padding(.horizontal, 5).padding(.vertical, 3)
                        .background(AppColor.header)
                        .cornerRadius(8)
                }
            }
            if let first = doc.photos.first, let img = first.image {
                Image(nsImage: img).resizable().scaledToFit().frame(height: 76).cornerRadius(4)
            } else {
                Rectangle().fill(Color.gray.opacity(0.06))
                    .overlay(Text("上传图片后显示在此").font(.system(size: 9)).foregroundColor(.secondary))
                    .frame(height: 76).cornerRadius(4)
            }
            HStack(spacing: 4) {
                Text("○ 计划　● 完成　▲ 风险").font(.system(size: 8.5)).foregroundColor(.secondary)
            }
        }
        .frame(width: 220, alignment: .leading)
    }
}
