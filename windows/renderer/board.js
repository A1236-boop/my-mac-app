// 一页纸看板 Canvas 渲染：所见即所得，导出 PNG 与屏幕显示共用同一绘制逻辑
const Board = (() => {
  const W = 1140, H = 800;
  const C = {
    header: '#dbedf4', divider: '#c6d2dc', ink: '#222a33', muted: '#5c6a78',
    green: '#21995c', yellow: '#eeae22', red: '#d64040', blue: '#285a92',
    navy: '#1a4270', pale: '#f7f9fb', light: '#eef3f7'
  };
  const FONT = '"Microsoft YaHei","PingFang SC","Segoe UI",sans-serif';

  function f(ctx, size, bold = false) { ctx.font = `${bold ? '700 ' : ''}${size}px ${FONT}`; }
  function txt(ctx, s, x, y, size = 10, color = C.ink, align = 'left', bold = false, maxW = 0) {
    f(ctx, size, bold); ctx.fillStyle = color; ctx.textAlign = align; ctx.textBaseline = 'middle';
    let str = String(s == null ? '' : s);
    if (maxW > 0 && ctx.measureText(str).width > maxW) {
      while (str.length > 1 && ctx.measureText(str + '…').width > maxW) str = str.slice(0, -1);
      str += '…';
    }
    ctx.fillText(str, x, y);
  }
  function rect(ctx, x, y, w, h, fill, stroke = null, lw = 0.6) {
    if (fill) { ctx.fillStyle = fill; ctx.fillRect(x, y, w, h); }
    if (stroke) { ctx.strokeStyle = stroke; ctx.lineWidth = lw; ctx.strokeRect(x + 0.3, y + 0.3, w - 0.6, h - 0.6); }
  }
  function round(ctx, x, y, w, h, r, fill) {
    ctx.beginPath(); ctx.moveTo(x + r, y); ctx.arcTo(x + w, y, x + w, y + h, r);
    ctx.arcTo(x + w, y + h, x, y + h, r); ctx.arcTo(x, y + h, x, y, r);
    ctx.arcTo(x, y, x + w, y, r); ctx.closePath(); ctx.fillStyle = fill; ctx.fill();
  }
  function levelColor(lv) { return lv === 1 ? C.green : lv === 2 ? C.yellow : lv === 3 ? C.red : '#9aa7b4'; }
  function budgetLevel(budget, spent) {
    if (!(budget > 0)) return spent > 0 ? 3 : 1;
    const r = (spent - budget) / budget;
    return r <= 0 ? 1 : r <= 0.10 ? 2 : 3;
  }
  function shortDate(s) {
    if (!s) return '';
    const m = /^(\d{4})-(\d{1,2})-(\d{1,2})/.exec(String(s));
    return m ? `${+m[2]}/${+m[3]}` : String(s).slice(5, 10).replace(/^0/, '');
  }
  function todayStr(doc) {
    const s = String(doc.createdAt || '').slice(0, 10);
    const m = /^(\d{4})-(\d{1,2})-(\d{1,2})/.exec(s);
    return m ? `${m[1]}年${+m[2]}月${+m[3]}日` : s;
  }
  function verticalGoal(ctx, title, x, y, w, h) {
    rect(ctx, x, y, w, h, C.header, C.divider, 0.5);
    const chars = Array.from(title || '目标');
    const size = Math.min(8.5, Math.max(5.5, 40 / Math.max(1, chars.length)));
    f(ctx, size, true); ctx.fillStyle = C.navy; ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
    const step = Math.min(size + 1.1, (h - 4) / Math.max(1, chars.length));
    const total = step * chars.length;
    const start = y + (h - total) / 2 + step / 2;
    chars.forEach((ch, i) => ctx.fillText(ch, x + w / 2, start + i * step));
  }
  function card(ctx, x, y, w, h, title) {
    rect(ctx, x, y, w, h, '#fff', C.divider, 0.8);
    rect(ctx, x, y, w, 22, C.header, C.divider, 0.6);
    txt(ctx, title, x + 8, y + 11, 9.5, C.navy, 'left', true);
  }

  function drawHeader(ctx, doc, logoImg) {
    rect(ctx, 0, 0, W, 84, C.header);
    rect(ctx, 0, 83, W, 1, C.divider);
    txt(ctx, doc.company || '公司名称', 12, 18, 15, C.navy, 'left', true);
    if (logoImg) {
      const ratio = Math.min(70 / logoImg.width, 34 / logoImg.height);
      ctx.drawImage(logoImg, W - 20 - logoImg.width * ratio, 5, logoImg.width * ratio, logoImg.height * ratio);
    }
    txt(ctx, '项目负责人：', 12, 42, 11.5, C.ink, 'left', true);
    txt(ctx, doc.manager || '____', 82, 42, 11.5, C.ink, 'left', true);
    txt(ctx, '项目名称：', 190, 42, 11.5, C.ink, 'left', true);
    txt(ctx, doc.name || '____', 260, 42, 11.5, C.navy, 'left', true, 520);
    txt(ctx, todayStr(doc), W - 14, 42, 10, C.muted, 'right', true);
    rect(ctx, 10, 55, W - 20, 24, '#fff', C.divider, 0.5);
    txt(ctx, '项目目标：', 16, 67, 10.5, C.navy, 'left', true);
    txt(ctx, doc.objective || '（请在「信息录入」填写项目目标）', 82, 67, 10.5, doc.objective ? C.ink : '#9aa7b4', 'left', false, W - 100);
  }

  function drawMatrix(ctx, doc) {
    const X = 10, Y = 88, rowH = 18;
    const gw = 21, seqW = 24, taskW = 216, cellW = 34, ownW = 60;
    const heads = ['序', '主要任务', '项目完成日期（12 个报告期）', '责任人'];
    const widths = [seqW, taskW, cellW * 12, ownW];
    // 表头
    for (let g = 0; g < 4; g++) {
      const t = doc.goals[g] ? doc.goals[g].title : '';
      verticalGoal(ctx, t || `目标${g + 1}`, X + g * gw, Y, gw, 46);
    }
    let cx = X + 84;
    heads.forEach((h, i) => {
      rect(ctx, cx, Y, widths[i], 46, C.header, C.divider, 0.5);
      txt(ctx, h, cx + widths[i] / 2, Y + 23, 9.5, C.navy, 'center', true, widths[i] - 4);
      cx += widths[i];
    });
    // 25 行
    doc.tasks.slice(0, 25).forEach((row, idx) => {
      const y = Y + 46 + idx * rowH;
      const bg = idx >= 20 ? C.pale : '#fff';
      for (let g = 0; g < 4; g++) {
        rect(ctx, X + g * gw, y, gw, rowH, bg, C.divider, 0.4);
        if (row.goalMarks && row.goalMarks[g]) txt(ctx, '●', X + g * gw + gw / 2, y + rowH / 2, 8, C.blue, 'center');
      }
      let x = X + 84;
      rect(ctx, x, y, seqW, rowH, bg, C.divider, 0.4);
      txt(ctx, row.number, x + seqW / 2, y + rowH / 2, 9, C.ink, 'center', !!row.isQualitative); x += seqW;
      rect(ctx, x, y, taskW, rowH, bg, C.divider, 0.4);
      txt(ctx, row.title, x + 5, y + rowH / 2, 9.5, C.ink, 'left', false, taskW - (row.isQualitative ? 20 : 10));
      if (row.isQualitative && row.qualitativeLevel > 0) {
        ctx.beginPath(); ctx.arc(x + taskW - 9, y + rowH / 2, 4, 0, Math.PI * 2);
        ctx.fillStyle = levelColor(row.qualitativeLevel); ctx.fill();
      }
      x += taskW;
      for (let p = 0; p < 12; p++) {
        const c = row.cells[p] || 0;
        rect(ctx, x + p * cellW, y, cellW, rowH, c === 3 ? '#fdecec' : bg, C.divider, 0.4);
        if (c) txt(ctx, c === 2 ? '●' : c === 1 ? '○' : '▲', x + p * cellW + cellW / 2, y + rowH / 2,
          c === 2 ? 10 : 9, c === 2 ? C.green : c === 3 ? C.red : C.blue, 'center', c === 2);
      }
      x += cellW * 12;
      rect(ctx, x, y, ownW, rowH, bg, C.divider, 0.4);
      txt(ctx, row.owner || '', x + ownW / 2, y + rowH / 2, 9, C.ink, 'center', true);
    });
    // 日期带
    const dy = Y + 46 + 25 * rowH;
    rect(ctx, X, dy, 84 + seqW + taskW, 20, C.light, C.divider, 0.4);
    txt(ctx, '报告期 →', X + 108, dy + 10, 8.5, C.navy, 'center', true);
    for (let p = 0; p < 12; p++) {
      rect(ctx, X + 84 + seqW + taskW + p * cellW, dy, cellW, 20, C.light, C.divider, 0.4);
      txt(ctx, shortDate(doc.phases[p] && doc.phases[p].date), X + 84 + seqW + taskW + p * cellW + cellW / 2, dy + 10, 7.5, C.ink, 'center');
    }
    rect(ctx, X + 84 + seqW + taskW + 408, dy, ownW, 20, C.light, C.divider, 0.4);
    txt(ctx, '成员', X + 84 + seqW + taskW + 408 + ownW / 2, dy + 10, 8.5, C.navy, 'center', true);
  }

  function drawSideCharts(ctx, doc, st) {
    const X = 812, Wd = 318, Y = 88;
    // 1) 完成率环
    card(ctx, X, Y, Wd, 126, '整体完成率与进度点阵');
    const cx = X + 58, cy = Y + 74, r = 38;
    ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.lineWidth = 10; ctx.strokeStyle = '#e6edf3'; ctx.stroke();
    if (st.progress > 0) {
      ctx.beginPath(); ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * st.progress);
      ctx.lineWidth = 10; ctx.strokeStyle = st.riskCells ? C.yellow : C.green; ctx.stroke();
    }
    txt(ctx, Math.round(st.progress * 100) + '%', cx, cy - 2, 19, C.navy, 'center', true);
    txt(ctx, '完成率', cx, cy + 16, 9, C.muted, 'center');
    const sx = X + 114;
    const kv = [
      ['计划格', st.planCells, C.blue], ['完成格', st.doneCells, C.green],
      ['风险格', st.riskCells, C.red], ['完成任务', st.taskDoneCount, C.navy]
    ];
    kv.forEach((it, i) => {
      const yy = Y + 42 + i * 21;
      ctx.beginPath(); ctx.arc(sx, yy, 4, 0, Math.PI * 2); ctx.fillStyle = it[2]; ctx.fill();
      txt(ctx, it[0], sx + 10, yy, 9.5, C.muted, 'left');
      txt(ctx, it[1], X + Wd - 14, yy, 10.5, C.ink, 'right', true);
    });
    // 2) 12 期趋势柱图
    const Y2 = Y + 132;
    card(ctx, X, Y2, Wd, 146, '12 个报告期进度趋势');
    const plotX = X + 26, plotW = Wd - 40, baseY = Y2 + 122, maxH = 82;
    let maxV = 1;
    for (let p = 0; p < 12; p++) maxV = Math.max(maxV, doc.phaseStats ? doc.phaseStats(p).plan : calcPhase(doc, p).plan);
    ctx.beginPath(); ctx.moveTo(plotX, baseY); ctx.lineTo(plotX + plotW, baseY); ctx.strokeStyle = C.divider; ctx.stroke();
    for (let p = 0; p < 12; p++) {
      const s = calcPhase(doc, p);
      const bw = 8, gap = plotW / 12, x = plotX + p * gap + (gap - bw * 2 - 2) / 2;
      rect(ctx, x, baseY - s.plan / maxV * maxH, bw, s.plan / maxV * maxH, '#a9c7e0');
      rect(ctx, x + bw + 2, baseY - s.done / maxV * maxH, bw, s.done / maxV * maxH, C.green);
      if (s.risk > 0) { ctx.beginPath(); ctx.arc(x + bw + 1, baseY - Math.max(s.plan, s.done) / maxV * maxH - 7, 3, 0, Math.PI * 2); ctx.fillStyle = C.red; ctx.fill(); }
      txt(ctx, String(p + 1), x + bw + 1, baseY + 10, 8, C.muted, 'center');
    }
    txt(ctx, '■ 计划   ■ 完成   ● 风险', X + Wd - 12, Y2 + 34, 8, C.muted, 'right');
    // 3) 预算对比条形图
    const Y3 = Y2 + 152;
    card(ctx, X, Y3, Wd, 144, '预算对比（原预算 / 已花费）');
    const bMax = Math.max(1, ...doc.budgets.map(b => Math.max(b.budget, b.spent)));
    doc.budgets.slice(0, 3).forEach((b, i) => {
      const yy = Y3 + 36 + i * 35;
      const lv = budgetLevel(b.budget, b.spent);
      txt(ctx, b.label, X + 10, yy + 4, 9.5, C.ink, 'left', true);
      const bx = X + 52, bw = Wd - 128;
      rect(ctx, bx, yy - 5, bw, 8, '#dfe8ef');
      rect(ctx, bx, yy - 5, bw * b.budget / bMax, 8, '#8fb4d4');
      rect(ctx, bx, yy + 5, bw, 8, '#f2f5f8');
      rect(ctx, bx, yy + 5, bw * b.spent / bMax, 8, levelColor(lv));
      txt(ctx, `${fmt(b.budget)} / ${fmt(b.spent)}`, X + Wd - 10, yy + 2, 9, levelColor(lv), 'right', true);
    });
    // 4) 健康度 + 责任人负载
    const Y4 = Y3 + 150;
    card(ctx, X, Y4, Wd, 88, '项目健康度与责任人负载');
    const risk = riskLevel(doc, st);
    txt(ctx, '健康度', X + 10, Y4 + 38, 9.5, C.ink, 'left', true);
    rect(ctx, X + 58, Y4 + 31, 110, 13, '#eef2f5');
    rect(ctx, X + 58, Y4 + 31, 110, 13, levelColor(risk));
    txt(ctx, ['', '良好', '关注', '风险'][risk], X + 174, Y4 + 38, 9.5, levelColor(risk), 'left', true);
    const owners = calcOwners(doc);
    txt(ctx, '责任人', X + 10, Y4 + 66, 9.5, C.ink, 'left', true);
    owners.forEach((o, i) => {
      const xx = X + 60 + i * 62;
      txt(ctx, o.name, xx, Y4 + 66, 9, C.muted, 'left', true);
      rect(ctx, xx + 20, Y4 + 61, 30, 9, '#eef2f5');
      rect(ctx, xx + 20, Y4 + 61, 30 * (o.done / Math.max(1, o.plan)), 9, C.green);
    });
  }

  function drawBottom(ctx, doc, st, thumbImg) {
    const Y = 608;
    // 左：汇总与预测
    card(ctx, 10, Y, 408, 182, '汇总、风险与预测');
    (doc.summary || []).slice(0, 4).forEach((s, i) => {
      const yy = Y + 36 + i * 36;
      txt(ctx, ['本期进展', '预算说明', '风险提示', '未来预测'][i], 20, yy, 9, C.navy, 'left', true);
      const words = String(s || '');
      // 自动换行，最多两行
      const lines = wrap(ctx, words, 378, 9.5);
      lines.slice(0, 2).forEach((ln, k) => txt(ctx, ln, 20, yy + 14 + k * 13, 9.5, C.ink));
    });
    // 中：预算明细
    card(ctx, 426, Y, 342, 182, '预算明细与偏差');
    txt(ctx, '类别', 436, Y + 36, 9, C.navy, 'left', true);
    txt(ctx, '原预算', 540, Y + 36, 9, C.navy, 'right', true);
    txt(ctx, '已花费', 618, Y + 36, 9, C.navy, 'right', true);
    txt(ctx, '偏差', 700, Y + 36, 9, C.navy, 'right', true);
    txt(ctx, '状态', 754, Y + 36, 9, C.navy, 'center', true);
    doc.budgets.slice(0, 3).forEach((b, i) => {
      const yy = Y + 60 + i * 27;
      const lv = budgetLevel(b.budget, b.spent);
      const d = b.spent - b.budget;
      txt(ctx, b.label, 436, yy, 9.5, C.ink, 'left', true);
      txt(ctx, fmt(b.budget), 540, yy, 9.5, C.ink, 'right');
      txt(ctx, fmt(b.spent), 618, yy, 9.5, C.ink, 'right');
      txt(ctx, (d > 0 ? '+' : '') + fmt(d), 700, yy, 9.5, levelColor(lv), 'right', true);
      round(ctx, 736, yy - 8, 24, 16, 8, levelColor(lv));
      txt(ctx, ['', '绿', '黄', '红'][lv], 748, yy, 9, '#fff', 'center', true);
      rect(ctx, 434, yy + 14, 326, 0.6, C.divider);
    });
    const tb = doc.budgets.reduce((s, b) => s + b.budget, 0), ts = doc.budgets.reduce((s, b) => s + b.spent, 0);
    txt(ctx, '合计', 436, Y + 156, 10, C.navy, 'left', true);
    txt(ctx, fmt(tb), 540, Y + 156, 10, C.navy, 'right', true);
    txt(ctx, fmt(ts), 618, Y + 156, 10, C.navy, 'right', true);
    txt(ctx, (ts - tb > 0 ? '+' : '') + fmt(ts - tb), 700, Y + 156, 10, budgetLevel(tb, ts) === 1 ? C.green : budgetLevel(tb, ts) === 2 ? C.yellow : C.red, 'right', true);
    // 右：Matrix 五边形图 + A–E
    card(ctx, 776, Y, 354, 182, 'Matrix 五要素（定性目标 A–E）');
    drawRadar(ctx, 858, Y + 104, 56, doc);
    doc.tasks.slice(20, 25).forEach((t, i) => {
      const yy = Y + 38 + i * 28;
      const lv = t.qualitativeLevel || 0;
      ctx.beginPath(); ctx.arc(945, yy, 5, 0, Math.PI * 2); ctx.fillStyle = levelColor(lv); ctx.fill();
      txt(ctx, `${t.number}. ${t.title || '未填写'}`, 956, yy, 9.5, C.ink, 'left', false, 164);
    });
    if (thumbImg) {
      const ratio = Math.min(70 / thumbImg.width, 42 / thumbImg.height);
      ctx.drawImage(thumbImg, 1042, Y + 128, thumbImg.width * ratio, thumbImg.height * ratio);
    }
  }

  function drawRadar(ctx, cx, cy, r, doc) {
    const labels = ['A', 'B', 'C', 'D', 'E'];
    const vals = doc.tasks.slice(20, 25).map(t => [0, 1, 0.5, 0.8][t.qualitativeLevel || 0] || 0.2);
    for (let ring = 1; ring <= 3; ring++) {
      ctx.beginPath();
      for (let i = 0; i < 5; i++) {
        const a = -Math.PI / 2 + i * Math.PI * 2 / 5;
        const x = cx + Math.cos(a) * r * ring / 3, y = cy + Math.sin(a) * r * ring / 3;
        i ? ctx.lineTo(x, y) : ctx.moveTo(x, y);
      }
      ctx.closePath(); ctx.strokeStyle = '#d5e0e9'; ctx.lineWidth = 0.7; ctx.stroke();
    }
    ctx.beginPath();
    for (let i = 0; i < 5; i++) {
      const a = -Math.PI / 2 + i * Math.PI * 2 / 5;
      const x = cx + Math.cos(a) * r * vals[i], y = cy + Math.sin(a) * r * vals[i];
      i ? ctx.lineTo(x, y) : ctx.moveTo(x, y);
    }
    ctx.closePath(); ctx.fillStyle = 'rgba(40,90,146,.20)'; ctx.fill();
    ctx.strokeStyle = C.blue; ctx.lineWidth = 1.4; ctx.stroke();
    for (let i = 0; i < 5; i++) {
      const a = -Math.PI / 2 + i * Math.PI * 2 / 5;
      ctx.beginPath(); ctx.arc(cx + Math.cos(a) * r * vals[i], cy + Math.sin(a) * r * vals[i], 2.5, 0, Math.PI * 2);
      ctx.fillStyle = levelColor(doc.tasks[20 + i].qualitativeLevel || 0); ctx.fill();
      txt(ctx, labels[i], cx + Math.cos(a) * (r + 12), cy + Math.sin(a) * (r + 12), 9, C.navy, 'center', true);
    }
  }

  function calcPhase(doc, p) {
    let plan = 0, done = 0, risk = 0;
    for (const t of doc.tasks) {
      const c = t.cells[p] || 0;
      if (c >= 1) plan++; if (c === 2) done++; if (c === 3) risk++;
    }
    return { plan, done, risk };
  }
  function calcOwners(doc) {
    return ['A', 'B', 'C'].map(name => {
      let plan = 0, done = 0;
      for (const t of doc.tasks) if (t.owner === name) for (const c of t.cells) { if (c >= 1) plan++; if (c === 2) done++; }
      return { name, plan, done };
    });
  }
  function riskLevel(doc, st) {
    const tb = doc.budgets.reduce((s, b) => s + b.budget, 0), ts = doc.budgets.reduce((s, b) => s + b.spent, 0);
    const ratio = tb > 0 ? (ts - tb) / tb : 0;
    if (st.riskCells > 0 || ratio > 0.10) return 3;
    if (st.progress < 0.5 || ratio > 0) return 2;
    return 1;
  }
  function fmt(n) { return (Math.round((+n || 0) * 100) / 100).toString(); }
  function wrap(ctx, s, maxW, size) {
    f(ctx, size); const out = []; let line = '';
    for (const ch of String(s || '')) {
      if (ctx.measureText(line + ch).width > maxW && line) { out.push(line); line = ch; }
      else line += ch;
    }
    if (line) out.push(line);
    return out;
  }

  function render(canvas, doc, { scale = 1, logoImg = null, thumbImg = null } = {}) {
    canvas.width = W * scale; canvas.height = H * scale;
    canvas.style.width = W + 'px'; canvas.style.height = H + 'px';
    const ctx = canvas.getContext('2d');
    ctx.save(); ctx.scale(scale, scale);
    ctx.fillStyle = '#fff'; ctx.fillRect(0, 0, W, H);
    const st = OCRParse.stats(doc);
    st.taskDoneCount = doc.tasks.slice(0, 20).filter(t => {
      const p = t.cells.filter(c => c >= 1).length;
      return p > 0 && t.cells.filter(c => c === 2).length === p;
    }).length;
    drawHeader(ctx, doc, logoImg);
    drawMatrix(ctx, doc);
    drawSideCharts(ctx, doc, st);
    drawBottom(ctx, doc, st, thumbImg);
    ctx.restore();
    return canvas;
  }
  return { render, W, H, budgetLevel };
})();
