import Foundation
import SwiftUI
import AppKit

@MainActor
enum ExportService {

    static func renderPNG<V: View>(_ view: V, scale: CGFloat = 2) -> Data? {
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        guard let cg = renderer.cgImage else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        return rep.representation(using: .png, properties: [:])
    }

    @discardableResult
    static func savePNG(_ data: Data, named name: String) -> URL? {
        let url = defaultURL(name)
        try? data.write(to: url)
        return url
    }

    static func savePDF(from pngData: Data, named name: String) -> URL? {
        guard let img = NSImage(data: pngData),
              let rep = img.representations.first as? NSBitmapImageRep else { return nil }
        let w = CGFloat(rep.pixelsWide) / 2.0
        let h = CGFloat(rep.pixelsHigh) / 2.0
        var page = CGRect(x: 0, y: 0, width: w, height: h)
        let url = defaultURL(name)
        guard let ctx = CGContext(url as CFURL, mediaBox: &page, nil) else { return nil }
        ctx.beginPDFPage(nil as CFDictionary?)
        img.draw(in: page)
        ctx.endPDFPage()
        ctx.closePDF()
        return url
    }

    static func saveCSV(_ doc: ProjectDoc, named name: String) -> URL? {
        var lines: [String] = []
        func esc(_ s: String) -> String {
            "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        lines.append(esc("序号") + "," + esc("主要任务") + "," + esc("目标对齐") + "," + esc("负责人") + "," +
                     (1...12).map { esc("期\($0)") }.joined(separator: ",") + "," + esc("完成率"))
        for row in doc.tasks {
            let plan = row.cells.filter { $0 >= 1 }.count
            let done = row.cells.filter { $0 == 2 }.count
            let rate = plan > 0 ? "\(Int(round(Double(done) / Double(plan) * 100)))%" : "—"
            let marks = row.goalMarks.enumerated().compactMap { $0.element ? "目标\($0.offset + 1)" : nil }.joined(separator: "/")
            let cells = row.cells.map { c -> String in
                esc(c == 2 ? "●完成" : (c == 1 ? "○计划" : (c == 3 ? "▲风险" : "")))
            }.joined(separator: ",")
            lines.append([esc(row.number), esc(row.title), esc(marks), esc(row.owner), cells, esc(rate)].joined(separator: ","))
        }
        lines.append("")
        lines.append(esc("预算类别") + "," + esc("原预算") + "," + esc("已花费") + "," + esc("状态"))
        for b in doc.budgets {
            let lv = ProjectDoc.budgetLevel(budget: b.budget, spent: b.spent)
            lines.append([esc(b.label), esc(String(format: "%.1f", b.budget)), esc(String(format: "%.1f", b.spent)),
                          esc(["", "预算内", "轻微超支", "超支预警"][lv])].joined(separator: ","))
        }
        let csv = "\u{FEFF}" + lines.joined(separator: "\n")
        let url = defaultURL(name)
        try? csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    static func saveJSON(_ doc: ProjectDoc, named name: String) -> URL? {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted]
        guard let data = try? enc.encode(doc) else { return nil }
        let url = defaultURL(name)
        try? data.write(to: url)
        return url
    }

    static func defaultURL(_ name: String) -> URL {
        let dir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent(name)
    }

    static func open(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
