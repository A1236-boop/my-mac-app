import Foundation
import Vision
import AppKit

/// 使用 macOS 自带 Vision 引擎识别图片文字（支持简体中文，无需联网、无需安装依赖）
enum OCRService {

    struct Result {
        var fullText: String = ""
        var applied: [String] = []
        var doc: ProjectDoc
    }

    static func recognize(data: Data) -> String {
        guard let img = NSImage(data: data),
              let cg = img.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return "" }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "en-US"]
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: cg, options: [:])
        try? handler.perform([request])
        return (request.results ?? []).compactMap { obs -> (CGFloat, String)? in
            guard let cand = obs.topCandidates(1).first else { return nil }
            return (obs.boundingBox.origin.y, cand.string.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        .sorted { $0.0 > $1.0 }   // 从上到下
        .map { $0.1 }
        .joined(separator: "\n")
    }

    /// 将识别出的文字结构化填入项目，并自动驱动图表
    /// 约定：正则结果 m[0]=整串，m[1..]=第 1..n 个捕获组
    static func apply(text: String, to original: ProjectDoc) -> Result {
        var doc = original
        var applied: [String] = []
        let lines = text.split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }
        var extraLines: [String] = []
        var foundDates: [Date] = []
        let df = DateFormatter()
        df.dateFormat = "yyyy/M/d"
        let df2 = DateFormatter()
        df2.dateFormat = "yyyy-MM-dd"

        // 1) 先扫完整日期
        for line in lines {
            for m in matches(#"(\d{4})[/\-年.](\d{1,2})[/\-月.](\d{1,2})"#, in: line) where m.count >= 4 {
                let s = "\(m[1])/\(m[2])/\(m[3])"
                if let d = df.date(from: s) ?? df2.date(from: s), !foundDates.contains(d) {
                    foundDates.append(d)
                }
            }
        }
        if foundDates.isEmpty {
            for line in lines {
                for m in matches(#"(?<!\d)(\d{1,2})[/\-月](\d{1,2})"#, in: line) where m.count >= 3 {
                    if let d = df.date(from: "2026/\(m[1])/\(m[2])"), !foundDates.contains(d) {
                        foundDates.append(d)
                    }
                }
            }
        }
        if !foundDates.isEmpty {
            for i in 0..<min(12, foundDates.count) {
                if i < doc.phases.count { doc.phases[i].date = foundDates[i] }
                else { doc.phases.append(PhaseItem(date: foundDates[i])) }
            }
            applied.append("报告期日期 \(foundDates.count) 个")
        }

        // 2) 逐行识别任务、项目信息、预算与百分比
        for line in lines {
            if line.isEmpty { continue }

            // 数字编号任务：1. xxx / 1、xxx / 1) xxx
            if let m = firstMatch(#"^\s*(\d{1,2})\s*[.、)）:：]\s*(.+)$"#, in: line),
               m.count >= 3, let idx = Int(m[1]), (1...20).contains(idx) {
                doc.tasks[idx - 1].title = m[2]
                applyHints(m[2], to: &doc.tasks[idx - 1])
                applied.append("任务 \(idx)：\(m[2])")
                continue
            }
            // 字母定性目标：A. xxx
            if let m = firstMatch(#"^\s*([A-Ea-e])\s*[.、)）:：]\s*(.+)$"#, in: line), m.count >= 3 {
                let letter = m[1].uppercased()
                if let idx = ["A","B","C","D","E"].firstIndex(of: letter), idx < 5 {
                    doc.tasks[20 + idx].title = m[2]
                    if m[2].contains("风险") || m[2].contains("延期") { doc.tasks[20 + idx].qualitativeLevel = 3 }
                    else if m[2].contains("完成") || m[2].contains("通过") || m[2].contains("达标") { doc.tasks[20 + idx].qualitativeLevel = 1 }
                    applied.append("定性目标 \(letter)：\(m[2])")
                    continue
                }
            }
            // 项目信息
            if doc.name.isEmpty, let m = firstMatch(#"项目名称\s*[:：]?\s*(.{2,})$"#, in: line), m.count >= 2 {
                doc.name = m[1]; applied.append("项目名称：\(m[1])"); continue
            }
            if doc.manager.isEmpty, let m = firstMatch(#"负责人\s*[:：]?\s*(.{2,12})$"#, in: line), m.count >= 2 {
                doc.manager = m[1]; applied.append("负责人：\(m[1])"); continue
            }
            if doc.company == "公司名称", let m = firstMatch(#"公司(?:名称)?\s*[:：]?\s*(.{2,})$"#, in: line), m.count >= 2 {
                doc.company = m[1]; applied.append("公司：\(m[1])"); continue
            }
            // 预算行：其它/费用/资本 50 / 15
            if let m = firstMatch(#"(其它|其他|费用|资本)\s*[:：]?\s*(\d+(?:\.\d+)?)\s*(?:/|\s|原预算|已花费)?\s*(\d+(?:\.\d+)?)?"#, in: line),
               m.count >= 3 {
                let label = m[1] == "其他" ? "其它" : m[1]
                if let rowIdx = doc.budgets.firstIndex(where: { $0.label == label }) {
                    if let b = Double(m[2]) { doc.budgets[rowIdx].budget = b }
                    if m.count >= 4, !m[3].isEmpty, let s = Double(m[3]) { doc.budgets[rowIdx].spent = s }
                    applied.append("预算 \(label)")
                    continue
                }
            }
            if let m = firstMatch(#"原预算\s*[:：]?\s*(\d+(?:\.\d+)?)"#, in: line), m.count >= 2, let v = Double(m[1]) {
                let avg = doc.budgets.isEmpty ? v : v / Double(doc.budgets.count)
                for i in 0..<doc.budgets.count { doc.budgets[i].budget = avg }
                applied.append("原预算合计 \(v)")
                continue
            }
            if let m = firstMatch(#"已花费\s*[:：]?\s*(\d+(?:\.\d+)?)"#, in: line), m.count >= 2, let v = Double(m[1]) {
                let avg = doc.budgets.isEmpty ? v : v / Double(doc.budgets.count)
                for i in 0..<doc.budgets.count { doc.budgets[i].spent = avg }
                applied.append("已花费合计 \(v)")
                continue
            }
            // 独立百分比：整体进度
            if let m = firstMatch(#"^\s*(?:完成率|进度|整体进度)?\s*[:：]?\s*(\d{1,3})\s*%\s*$"#, in: line),
               m.count >= 2, let pct = Int(m[1]), (0...100).contains(pct) {
                let target = Int(round(Double(doc.planCells) * Double(pct) / 100.0))
                var count = 0
                for i in 0..<doc.tasks.count {
                    for j in 0..<doc.tasks[i].cells.count where doc.tasks[i].cells[j] >= 1 {
                        if count < target { doc.tasks[i].cells[j] = 2; count += 1 }
                    }
                }
                applied.append("整体进度 \(pct)%")
                continue
            }
            if line.count >= 3 { extraLines.append(line) }
        }

        if !extraLines.isEmpty {
            let joined = extraLines.prefix(4).joined(separator: "；")
            let prefix = "图片识别："
            if doc.summary[0].isEmpty { doc.summary[0] = prefix + joined }
            else if !doc.summary[0].hasPrefix(prefix) { doc.summary[0] = prefix + joined + "｜" + doc.summary[0] }
            applied.append("摘要补充 \(extraLines.count) 条")
        }
        if applied.isEmpty && !text.isEmpty {
            doc.summary[0] = "图片识别内容：" + String(text.replacingOccurrences(of: "\n", with: "；").prefix(160))
            applied.append("文字已写入汇总与预测")
        }
        return Result(fullText: text, applied: applied, doc: doc)
    }

    // MARK: 行内提示解析

    private static func applyHints(_ s: String, to row: inout TaskRow) {
        if let m = firstMatch(#"(\d{1,3})\s*%"#, in: s), m.count >= 2, let pct = Int(m[1]) {
            let plan = row.cells.filter { $0 >= 1 }.count
            let target = max(1, Int(round(Double(max(plan, 12)) * Double(pct) / 100.0)))
            var done = 0
            for i in 0..<row.cells.count {
                if row.cells[i] == 0 { row.cells[i] = 1 }
                if done < target { row.cells[i] = 2; done += 1 }
                else if row.cells[i] == 2 { row.cells[i] = 1 }
            }
        }
        if s.contains("风险") || s.contains("延期") || s.contains("暂停") {
            if let idx = row.cells.firstIndex(of: 0) { row.cells[idx] = 3 }
        } else if s.contains("已完成") || s.contains("完成") || s.contains("通过") {
            if let idx = row.cells.firstIndex(where: { $0 == 1 }) ?? row.cells.firstIndex(of: 0) {
                row.cells[idx] = 2
            }
        }
        if let m = firstMatch(#"责任人\s*[:：]?\s*([A-E])"#, in: s), m.count >= 2 {
            row.owner = m[1]
        }
    }

    // MARK: 正则辅助

    private static func matches(_ pattern: String, in text: String) -> [[String]] {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return [] }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map { m in
            (0..<m.numberOfRanges).compactMap { i -> String? in
                let r = m.range(at: i)
                return r.location == NSNotFound ? nil : ns.substring(with: r)
            }
        }
    }

    private static func firstMatch(_ pattern: String, in text: String) -> [String]? {
        matches(pattern, in: text).first
    }
}
