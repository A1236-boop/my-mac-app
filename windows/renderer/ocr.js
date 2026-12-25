// 将识别出的文字结构化填入项目，口径与 Mac 版 OCRService.apply 一致
const OCRParse = (() => {
  function parseDate(s) {
    const m = /^(\d{4})[/\-年.](\d{1,2})[/\-月.](\d{1,2})/.exec(s);
    if (!m) return null;
    const y = +m[1], mo = +m[2], d = +m[3];
    if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
    return `${y}-${String(mo).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
  }
  function applyHints(s, row) {
    const pct = /\b(\d{1,3})\s*%/.exec(s);
    if (pct) {
      const p = +pct[1];
      if (p <= 100) {
        const plan = row.cells.filter(c => c >= 1).length;
        const target = Math.max(1, Math.round(Math.max(plan, 12) * p / 100));
        let done = 0;
        for (let i = 0; i < 12; i++) {
          if (row.cells[i] === 0) row.cells[i] = 1;
          if (done < target) { row.cells[i] = 2; done++; }
          else if (row.cells[i] === 2) row.cells[i] = 1;
        }
      }
    }
    if (/风险|延期|暂停/.test(s)) {
      const i = row.cells.indexOf(0);
      if (i >= 0) row.cells[i] = 3;
    } else if (/已完成|完成|通过/.test(s)) {
      let i = row.cells.indexOf(1); if (i < 0) i = row.cells.indexOf(0);
      if (i >= 0) row.cells[i] = 2;
    }
    const ow = /责任人\s*[:：]?\s*([A-E])/i.exec(s);
    if (ow) row.owner = ow[1].toUpperCase();
  }
  function apply(text, original) {
    const doc = JSON.parse(JSON.stringify(original));
    const applied = [];
    const lines = String(text || '').split(/\r?\n/).map(s => s.trim()).filter(Boolean);
    const foundDates = [];
    for (const line of lines) {
      const re = /(\d{4})[/\-年.](\d{1,2})[/\-月.](\d{1,2})/g;
      let m;
      while ((m = re.exec(line)) !== null) {
        const d = parseDate(m[0]);
        if (d && !foundDates.includes(d)) foundDates.push(d);
      }
    }
    if (!foundDates.length) {
      for (const line of lines) {
        const re = /(?<!\d)(\d{1,2})[/\-月](\d{1,2})/g;
        let m;
        while ((m = re.exec(line)) !== null) {
          const d = parseDate(`2026/${m[1]}/${m[2]}`);
          if (d && !foundDates.includes(d)) foundDates.push(d);
        }
      }
    }
    if (foundDates.length) {
      for (let i = 0; i < Math.min(12, foundDates.length); i++) doc.phases[i].date = foundDates[i];
      applied.push(`报告期日期 ${foundDates.length} 个`);
    }
    const extraLines = [];
    for (const line of lines) {
      let m = /^\s*(\d{1,2})\s*[.、)）:：]\s*(.+)$/.exec(line);
      if (m && +m[1] >= 1 && +m[1] <= 20) {
        const idx = +m[1];
        doc.tasks[idx - 1].title = m[2];
        applyHints(m[2], doc.tasks[idx - 1]);
        applied.push(`任务 ${idx}：${m[2]}`);
        continue;
      }
      m = /^\s*([A-Ea-e])\s*[.、)）:：]\s*(.+)$/.exec(line);
      if (m) {
        const letter = m[1].toUpperCase();
        const idx = ['A','B','C','D','E'].indexOf(letter);
        if (idx >= 0) {
          doc.tasks[20 + idx].title = m[2];
          if (/风险|延期/.test(m[2])) doc.tasks[20 + idx].qualitativeLevel = 3;
          else if (/完成|通过|达标/.test(m[2])) doc.tasks[20 + idx].qualitativeLevel = 1;
          applied.push(`定性目标 ${letter}：${m[2]}`);
          continue;
        }
      }
      if (!doc.name && (m = /项目名称\s*[:：]?\s*(.{2,})$/.exec(line))) {
        doc.name = m[1]; applied.push(`项目名称：${m[1]}`); continue;
      }
      if (!doc.manager && (m = /负责人\s*[:：]?\s*(.{2,12})$/.exec(line))) {
        doc.manager = m[1]; applied.push(`负责人：${m[1]}`); continue;
      }
      if (doc.company === '公司名称' && (m = /公司(?:名称)?\s*[:：]?\s*(.{2,})$/.exec(line))) {
        doc.company = m[1]; applied.push(`公司：${m[1]}`); continue;
      }
      m = /(其它|其他|费用|资本)\s*[:：]?\s*(\d+(?:\.\d+)?)\s*(?:\/|\s|原预算|已花费)?\s*(\d+(?:\.\d+)?)?/.exec(line);
      if (m) {
        const label = m[1] === '其他' ? '其它' : m[1];
        const row = doc.budgets.find(b => b.label === label);
        if (row) {
          row.budget = +m[2];
          if (m[3]) row.spent = +m[3];
          applied.push(`预算 ${label}`);
          continue;
        }
      }
      if ((m = /原预算\s*[:：]?\s*(\d+(?:\.\d+)?)/.exec(line))) {
        const avg = +m[1] / Math.max(1, doc.budgets.length);
        doc.budgets.forEach(b => b.budget = avg); applied.push(`原预算合计 ${m[1]}`); continue;
      }
      if ((m = /已花费\s*[:：]?\s*(\d+(?:\.\d+)?)/.exec(line))) {
        const avg = +m[1] / Math.max(1, doc.budgets.length);
        doc.budgets.forEach(b => b.spent = avg); applied.push(`已花费合计 ${m[1]}`); continue;
      }
      if ((m = /^\s*(?:完成率|进度|整体进度)?\s*[:：]?\s*(\d{1,3})\s*%\s*$/.exec(line))) {
        const pct = +m[1];
        if (pct <= 100) {
          const plan = stats(doc).planCells;
          const target = Math.round(plan * pct / 100);
          let count = 0;
          for (const t of doc.tasks) for (let j = 0; j < 12; j++) {
            if (t.cells[j] >= 1 && count < target) { t.cells[j] = 2; count++; }
          }
          applied.push(`整体进度 ${pct}%`);
          continue;
        }
      }
      if (line.length >= 3) extraLines.push(line);
    }
    if (extraLines.length) {
      const joined = extraLines.slice(0, 4).join('；');
      const prefix = '图片识别：';
      if (!doc.summary[0]) doc.summary[0] = prefix + joined;
      else if (!doc.summary[0].startsWith(prefix)) doc.summary[0] = prefix + joined + '｜' + doc.summary[0];
      applied.push(`摘要补充 ${extraLines.length} 条`);
    }
    if (!applied.length && text) {
      doc.summary[0] = '图片识别内容：' + text.replace(/\s+/g, '；').slice(0, 160);
      applied.push('文字已写入汇总与预测');
    }
    return { doc, applied, fullText: text };
  }
  function stats(doc) {
    let planCells = 0, doneCells = 0, riskCells = 0;
    for (const t of doc.tasks) for (const c of t.cells) {
      if (c >= 1) planCells++;
      if (c === 2) doneCells++;
      if (c === 3) riskCells++;
    }
    return { planCells, doneCells, riskCells, progress: planCells ? doneCells / planCells : 0 };
  }
  return { apply, stats };
})();
