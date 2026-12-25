const APP_VERSION = '1.0.1';
let doc = null;
let imageCache = {}; // dataURL -> Image
let lastOcrResult = null;

const $ = s => document.querySelector(s);
const $$ = s => Array.from(document.querySelectorAll(s));
const esc = s => String(s == null ? '' : s).replace(/[&<>"']/g, c => ({ '&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;' }[c]));

function uid() { return 'id-' + Math.random().toString(36).slice(2, 10); }
function isoDate(offsetMonths = 0) {
  const d = new Date(); d.setMonth(d.getMonth() + offsetMonths);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
}
function blankDoc() {
  return {
    company: '公司名称', manager: '', name: '', objective: '', createdAt: isoDate(),
    goals: ['按期交付', '预算受控', '质量达标', '客户满意'].map(title => ({ id: uid(), title })),
    tasks: Array.from({ length: 20 }, (_, i) => ({
      id: uid(), number: String(i + 1), title: '', isQualitative: false,
      goalMarks: [false, false, false, false], cells: Array(12).fill(0), owner: '', qualitativeLevel: 0
    })).concat(['A','B','C','D','E'].map(l => ({
      id: uid(), number: l, title: '', isQualitative: true,
      goalMarks: [false, false, false, false], cells: Array(12).fill(0), owner: '', qualitativeLevel: 0
    }))),
    phases: Array.from({ length: 12 }, () => ({ id: uid(), date: isoDate() })),
    members: ['负责人名','负责人名','负责人名','负责人名','负责人名'],
    summary: ['','','',''],
    budgets: [
      { id: uid(), label: '其它', budget: 50, spent: 15 },
      { id: uid(), label: '费用', budget: 30, spent: 22 },
      { id: uid(), label: '资本', budget: 100, spent: 130 }
    ],
    photos: [], logo: null, ocrText: '', ocrApplied: []
  };
}
function demoDoc() {
  const d = blankDoc();
  d.company = '示例科技有限公司'; d.manager = '张明'; d.name = '智能仓储一期建设项目';
  d.objective = '在 12 个报告期内完成系统上线、设备联调与验收，预算受控、质量达标';
  d.members = ['张明','李华','王芳','赵强','陈静'];
  const titles = [
    '项目启动与需求确认','现状调研与流程梳理','总体方案设计评审','设备选型与采购下单',
    '核心系统安装部署','基础数据整理导入','接口开发与联调测试','仓位规划与标签打印',
    '现场设备到货验收','软硬件集成压力测试','关键用户培训','试运行与问题整改',
    '安全与权限审计','性能调优与容量评估','用户验收测试(UAT)','操作手册与制度归档',
    '正式切换上线','上线后一周值守','项目竣工决算','结项复盘与移交'
  ];
  for (let i = 0; i < 20; i++) {
    const t = d.tasks[i];
    t.title = titles[i];
    t.goalMarks = [i % 3 !== 2, i === 3 || i === 8 || i === 18 || i === 19, i % 4 === 0 || i === 9 || i === 14, i === 10 || i === 11 || i === 16 || i === 17];
    const start = Math.floor(i / 3), end = Math.min(11, start + 3 + (i % 3));
    for (let p = start; p <= end; p++) {
      if (p <= 6) t.cells[p] = 2;
      else if (i === 13 && p === 8) t.cells[p] = 3;
      else t.cells[p] = 1;
    }
    t.owner = ['A','B','C','A','B'][i % 5];
  }
  const qual = ['建筑完工','系统上线','验收通过','用户培训完成','文档移交完成'];
  const lv = [2,2,2,1,1];
  for (let i = 0; i < 5; i++) { d.tasks[20 + i].title = qual[i]; d.tasks[20 + i].qualitativeLevel = lv[i]; d.tasks[20 + i].owner = ['A','A','A','B','C'][i]; }
  d.phases = Array.from({ length: 12 }, (_, i) => ({ id: uid(), date: isoDate(i - 3) }));
  d.summary = [
    '本期完成核心部署与接口联调，整体进度符合计划。',
    '资本类支出略超预算，需在下一报告期控制采购变更。',
    '风险：设备到货周期波动，已与供应商确认备货。',
    '未来三个月预测：完成 UAT 与上线切换，预算偏差可收敛至 5% 以内。'
  ];
  return d;
}

function toast(msg) {
  const el = $('#toast'); el.textContent = msg; el.classList.add('show');
  clearTimeout(el._t); el._t = setTimeout(() => el.classList.remove('show'), 2800);
}
async function save() {
  try { await window.oppm.saveProject(JSON.stringify(doc)); } catch (e) {}
}
function loadImage(src, cb) {
  if (!src) return cb(null);
  if (imageCache[src]) return cb(imageCache[src]);
  const img = new Image();
  img.onload = () => { imageCache[src] = img; cb(img); };
  img.onerror = () => cb(null);
  img.src = src;
}
function renderBoard() {
  const logo = doc.logo && doc.logo.data;
  const thumb = doc.photos && doc.photos.length ? doc.photos[doc.photos.length - 1].data : null;
  loadImage(logo, () => loadImage(thumb, () => {
    Board.render($('#boardCanvas'), doc, {
      scale: 1,
      logoImg: logo ? imageCache[logo] : null,
      thumbImg: thumb ? imageCache[thumb] : null
    });
  }));
}
function refresh() { save(); renderBoard(); }

// ---------- 表单 ----------
function renderInfo() {
  const f = (label, key, val, ph = '') =>
    `<div class="field"><label>${label}</label><input type="text" data-info="${key}" value="${esc(val)}" placeholder="${ph}"></div>`;
  $('#infoForm').innerHTML = `
    <div class="card"><h3>基本信息</h3>
      <div class="grid cols-2">
        ${f('公司名称', 'company', doc.company)}
        ${f('项目负责人', 'manager', doc.manager)}
      </div>
      <div class="grid" style="margin-top:12px">
        ${f('项目名称', 'name', doc.name, '例如：智能仓储一期建设项目')}
        <div class="field"><label>项目目标</label><textarea data-info="objective" placeholder="用一句话写明项目目标">${esc(doc.objective)}</textarea></div>
      </div>
      <div class="grid cols-4" style="margin-top:12px">
        ${doc.goals.map((g, i) => f(`目标列 ${i + 1}（竖排显示）`, `goal:${i}`, g.title)).join('')}
      </div>
    </div>
    <div class="card"><h3>团队成员（5 人）</h3>
      <div class="grid cols-4">${doc.members.map((m, i) => f(`成员 ${i + 1}`, `member:${i}`, m)).join('')}</div>
    </div>
    <div class="card"><h3>12 个报告期日期</h3>
      <div class="grid cols-4">${doc.phases.map((p, i) => `<div class="field"><label>第 ${i + 1} 期</label><input type="date" data-phase="${i}" value="${esc((p.date || '').slice(0, 10))}"></div>`).join('')}</div>
    </div>
    <div class="card"><h3>汇总、风险与预测（显示在总览左下角）</h3>
      <div class="grid cols-2">${[
        ['本期进展', 0], ['预算说明', 1], ['风险提示', 2], ['未来预测', 3]
      ].map(([lb, i]) => `<div class="field"><label>${lb}</label><textarea data-summary="${i}">${esc(doc.summary[i] || '')}</textarea></div>`).join('')}</div>
    </div>`;
  $$('[data-info]').forEach(el => el.addEventListener('input', () => {
    const k = el.dataset.info;
    if (k.startsWith('goal:')) doc.goals[+k.split(':')[1]].title = el.value;
    else if (k.startsWith('member:')) doc.members[+k.split(':')[1]] = el.value;
    else doc[k] = el.value;
    refresh();
  }));
  $$('[data-phase]').forEach(el => el.addEventListener('change', () => { doc.phases[+el.dataset.phase].date = el.value; refresh(); }));
  $$('[data-summary]').forEach(el => el.addEventListener('input', () => { doc.summary[+el.dataset.summary] = el.value; refresh(); }));
}

function dotChar(v) { return v === 2 ? '●' : v === 1 ? '○' : v === 3 ? '▲' : ''; }
function dotClass(v) { return v ? 'c' + v : ''; }

function renderTasks() {
  const head = `<tr><th style="width:84px">目标对齐<br>（点 4 格）</th><th style="width:34px">序</th><th style="width:210px">任务名称 / 定性目标</th>` +
    Array.from({ length: 12 }, (_, i) => `<th style="width:30px">${i + 1}</th>`).join('') +
    `<th style="width:60px">责任人</th><th style="width:56px">定性<br>等级</th></tr>`;
  const rows = doc.tasks.map((t, idx) => `
    <tr class="${t.isQualitative ? 'qual' : ''}" data-row="${idx}">
      <td>${t.goalMarks.map((g, gi) => `<button class="dot goal ${g ? 'c1' : ''}" data-goal="${gi}" title="与目标 ${gi + 1} 对齐">${g ? '●' : ''}</button>`).join('')}</td>
      <td><b>${t.number}</b></td>
      <td><input type="text" data-title="${idx}" value="${esc(t.title)}" placeholder="${t.isQualitative ? '定性目标描述' : '输入任务名称'}"></td>
      ${t.cells.map((c, pi) => `<td><button class="dot ${dotClass(c)}" data-cell="${pi}" title="点一下切换：○计划 → ●完成 → ▲风险 → 空">${dotChar(c)}</button></td>`).join('')}
      <td><input type="text" data-owner="${idx}" value="${esc(t.owner)}" placeholder="A/B/C" style="text-align:center"></td>
      <td>${t.isQualitative ? `<button class="dot ${t.qualitativeLevel ? 'c' + t.qualitativeLevel : ''}" data-level="${idx}" title="点一下切换：未评 → 绿 → 黄 → 红">${t.qualitativeLevel ? '●' : ''}</button>` : ''}</td>
    </tr>`).join('');
  $('#tasksForm').innerHTML = `
    <div class="card"><h3>任务与进度（20 项主要任务 + A–E 定性目标）</h3>
      <div class="status">操作说明：直接在「任务名称」里打字；点 12 期圆点循环切换 <b>○ 计划 → ● 完成 → ▲ 风险 → 空</b>；点左侧 4 格标记与哪个目标对齐。所有改动自动保存并刷新总览图表。</div>
      <div style="overflow:auto"><table class="edit"><thead>${head}</thead><tbody>${rows}</tbody></table></div>
    </div>`;
  $$('[data-title]').forEach(el => el.addEventListener('input', () => { doc.tasks[+el.dataset.title].title = el.value; refresh(); }));
  $$('[data-owner]').forEach(el => el.addEventListener('input', () => { doc.tasks[+el.dataset.owner].owner = el.value.toUpperCase(); refresh(); }));
  $$('[data-goal]').forEach(el => el.addEventListener('click', () => {
    const r = doc.tasks[+el.closest('tr').dataset.row]; const g = +el.dataset.goal;
    r.goalMarks[g] = !r.goalMarks[g]; refresh(); renderTasks();
  }));
  $$('[data-cell]').forEach(el => el.addEventListener('click', () => {
    const r = doc.tasks[+el.closest('tr').dataset.row]; const p = +el.dataset.cell;
    r.cells[p] = (r.cells[p] + 1) % 4; refresh(); renderTasks();
  }));
  $$('[data-level]').forEach(el => el.addEventListener('click', () => {
    const r = doc.tasks[+el.closest('tr').dataset.row];
    r.qualitativeLevel = (r.qualitativeLevel + 1) % 4; refresh(); renderTasks();
  }));
}

function renderBudget() {
  const rows = doc.budgets.map((b, i) => {
    const lv = Board.budgetLevel(b.budget, b.spent);
    return `<tr>
      <td><input type="text" data-bl="${i}" value="${esc(b.label)}"></td>
      <td><input type="number" data-bb="${i}" value="${b.budget}" min="0" step="0.01"></td>
      <td><input type="number" data-bs="${i}" value="${b.spent}" min="0" step="0.01"></td>
      <td><span class="badge l${lv}">${['','正常（绿）','超支≤10%（黄）','超支>10%（红）'][lv]}</span></td>
    </tr>`;
  }).join('');
  $('#budgetForm').innerHTML = `
    <div class="card"><h3>预算录入（自动按绿 / 黄 / 红标示并刷新预算对比图）</h3>
      <table class="edit"><thead><tr><th style="width:180px">类别</th><th style="width:180px">原预算</th><th style="width:180px">已花费</th><th>状态</th></tr></thead><tbody>${rows}</tbody></table>
      <div class="status" style="margin-top:12px">口径：不超支 = 绿；超支 ≤10% = 黄；超支 &gt;10% = 红。图表与总览右下角预算明细同步计算。</div>
    </div>`;
  $$('[data-bl]').forEach(el => el.addEventListener('input', () => { doc.budgets[+el.dataset.bl].label = el.value; refresh(); renderBudget(); }));
  $$('[data-bb]').forEach(el => el.addEventListener('input', () => { doc.budgets[+el.dataset.bb].budget = +el.value || 0; refresh(); renderBudget(); }));
  $$('[data-bs]').forEach(el => el.addEventListener('input', () => { doc.budgets[+el.dataset.bs].spent = +el.value || 0; refresh(); renderBudget(); }));
}

function renderPhoto() {
  const photos = (doc.photos || []).map((p, i) => `
    <div class="photo-item"><img src="${p.data}" alt="${esc(p.name)}">
      <div class="name" title="${esc(p.name)}">${esc(p.name)}</div>
      <button data-logo="${i}">${doc.logo && doc.logo.id === p.id ? '已设为 Logo' : '设为 Logo'}</button>
      <button data-del="${i}">删除</button>
    </div>`).join('');
  $('#photoForm').innerHTML = `
    <div class="card"><h3>上传图片自动识别成图表</h3>
      <div class="dropzone" id="dropzone">
        <div class="big">点这里选择图片，或把图片直接拖进来</div>
        <div class="sub">支持 PNG / JPG / BMP / WebP；使用本机离线中文识别，不联网、不上传</div>
      </div>
      <div class="action-row">
        <button id="pickBtn">选择图片…</button>
        <button class="ghost" id="clearOcr">清空识别记录</button>
      </div>
      <div id="ocrStatus" class="status">尚未识别图片。可上传进度表截图、现场照片、报表图片，系统会自动提取任务、百分比、日期、预算并填入表格、刷新所有图表。</div>
      ${lastOcrResult ? `
        <div class="status ok"><b>已自动填入：</b>${esc(lastOcrResult.applied.join('　｜　') || '未匹配到结构化字段，识别文字已写入汇总')}</div>
        <div class="field"><label>识别出的原文</label><pre class="ocr-text">${esc(lastOcrResult.fullText)}</pre></div>` : ''}
    </div>
    <div class="card"><h3>已上传的图片（${(doc.photos || []).length} 张）</h3>
      ${photos ? `<div class="photo-list">${photos}</div>` : '<div class="status">还没有上传图片。</div>'}
    </div>`;
  $('#pickBtn').onclick = () => pickImage();
  $('#dropzone').onclick = () => pickImage();
  $('#clearOcr').onclick = () => { doc.photos = []; doc.logo = null; doc.ocrText = ''; lastOcrResult = null; refresh(); renderPhoto(); toast('已清空图片与识别记录'); };
  const dz = $('#dropzone');
  dz.addEventListener('dragover', e => { e.preventDefault(); dz.classList.add('over'); });
  dz.addEventListener('dragleave', () => dz.classList.remove('over'));
  dz.addEventListener('drop', e => {
    e.preventDefault(); dz.classList.remove('over');
    const file = e.dataTransfer.files && e.dataTransfer.files[0];
    if (file) handleImage(file.path, file.name, file.type);
  });
  $$('[data-logo]').forEach(el => el.addEventListener('click', () => {
    const p = doc.photos[+el.dataset.logo]; doc.logo = doc.logo && doc.logo.id === p.id ? null : p; refresh(); renderPhoto();
  }));
  $$('[data-del]').forEach(el => el.addEventListener('click', () => {
    const i = +el.dataset.del; const p = doc.photos[i];
    if (doc.logo && doc.logo.id === p.id) doc.logo = null;
    doc.photos.splice(i, 1); refresh(); renderPhoto();
  }));
}

async function pickImage() {
  const r = await window.oppm.pickImageDialog();
  if (r) handleImage(r.path, r.name, r.mime);
}
async function handleImage(filePath, name, mime) {
  const st = $('#ocrStatus');
  st.className = 'status'; st.textContent = '正在识别图片文字，首次识别约需 3–8 秒，请稍候…';
  try {
    const data = await window.oppm.readFileAsDataURL(filePath);
    const photo = { id: uid(), name, data, ocrText: '', createdAt: new Date().toISOString() };
    doc.photos.push(photo);
    if (!doc.logo) doc.logo = photo;
    const ocr = await window.oppm.ocrImage(filePath);
    photo.ocrText = ocr.text; doc.ocrText = ocr.text;
    const res = OCRParse.apply(ocr.text, doc);
    doc = res.doc;
    doc.ocrApplied = res.applied;
    lastOcrResult = res;
    refresh(); renderInfo(); renderTasks(); renderBudget(); renderPhoto();
    toast(`识别完成，自动填入 ${res.applied.length} 项`);
  } catch (e) {
    st.className = 'status err'; st.textContent = '识别失败：' + (e.message || e);
    refresh(); renderPhoto();
  }
}

// ---------- 导出 ----------
function csvEscape(v) { const s = String(v == null ? '' : v); return /[",\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s; }
async function doExport(act) {
  const stamp = new Date().toISOString().slice(0, 10);
  const base = (doc.name || '一页纸项目管理').replace(/[\\/:*?"<>|]/g, '_');
  if (act === 'png') {
    const c = document.createElement('canvas');
    Board.render(c, doc, {
      scale: 2,
      logoImg: doc.logo ? imageCache[doc.logo.data] : null,
      thumbImg: doc.photos && doc.photos.length ? imageCache[doc.photos[doc.photos.length - 1].data] : null
    });
    const dataUrl = c.toDataURL('image/png');
    const buf = Uint8Array.from(atob(dataUrl.split(',')[1]), ch => ch.charCodeAt(0));
    const r = await window.oppm.saveExport({ defaultName: `${base}-${stamp}.png`, ext: 'png', buffer: buf });
    if (r.ok) toast('已导出高清 PNG：' + r.filePath);
  } else if (act === 'pdf') {
    const r = await window.oppm.printToPdf(`${base}-${stamp}.pdf`);
    if (r.ok) toast('已导出 PDF：' + r.filePath);
  } else if (act === 'csv') {
    const lines = [['类型', '序号', '名称', '内容/状态', '责任人', '数值1', '数值2']];
    lines.push(['项目', '', '公司名称', doc.company, doc.manager, '', '']);
    lines.push(['项目', '', '项目名称', doc.name, '', '', '']);
    lines.push(['项目', '', '项目目标', doc.objective, '', '', '']);
    doc.tasks.forEach(t => lines.push([t.isQualitative ? '定性目标' : '主要任务', t.number, t.title,
      t.cells.map(c => dotChar(c)).join(' '), t.owner, t.goalMarks.map(g => g ? '1' : '0').join(''), t.qualitativeLevel || '']));
    doc.budgets.forEach(b => lines.push(['预算', '', b.label, ['','绿','黄','红'][Board.budgetLevel(b.budget, b.spent)], '', b.budget, b.spent]));
    doc.summary.forEach((s, i) => lines.push(['汇总', '', ['本期进展','预算说明','风险提示','未来预测'][i], s, '', '', '']));
    const csv = '\uFEFF' + lines.map(r => r.map(csvEscape).join(',')).join('\r\n');
    const r = await window.oppm.saveExport({ defaultName: `${base}-明细-${stamp}.csv`, ext: 'csv', buffer: new TextEncoder().encode(csv) });
    if (r.ok) toast('已导出 CSV：' + r.filePath);
  } else if (act === 'json') {
    const r = await window.oppm.saveExport({ defaultName: `${base}-工程-${stamp}.json`, ext: 'json', buffer: new TextEncoder().encode(JSON.stringify(doc, null, 2)) });
    if (r.ok) toast('已保存工程文件：' + r.filePath);
  } else if (act === 'open') {
    const text = await window.oppm.openJsonDialog();
    if (text) { try { doc = JSON.parse(text); lastOcrResult = null; refresh(); renderAll(); toast('工程文件已打开'); } catch (e) { toast('工程文件格式错误'); } }
  } else if (act === 'save') { return doExport('json'); }
  else if (act === 'clear') { doc = blankDoc(); lastOcrResult = null; refresh(); renderAll(); toast('已清空为空白模板'); }
  else if (act === 'demo') { doc = demoDoc(); lastOcrResult = null; refresh(); renderAll(); toast('已恢复演示数据'); }
}

function renderAll() { renderInfo(); renderTasks(); renderBudget(); renderPhoto(); renderBoard(); }

// ---------- 初始化 ----------
async function init() {
  const saved = await window.oppm.loadProject();
  try { doc = saved ? JSON.parse(saved) : demoDoc(); } catch (e) { doc = demoDoc(); }
  if (!doc.tasks || doc.tasks.length < 25) doc = demoDoc();
  if (!doc.goals || doc.goals.length < 4) doc.goals = demoDoc().goals;
  if (!doc.phases || doc.phases.length < 12) doc.phases = demoDoc().phases;
  if (!doc.budgets) doc.budgets = demoDoc().budgets;
  if (!doc.summary) doc.summary = ['','','',''];
  if (!doc.photos) doc.photos = [];
  renderAll();

  $$('.tab').forEach(btn => btn.addEventListener('click', () => {
    $$('.tab').forEach(b => b.classList.remove('active'));
    $$('.page').forEach(p => p.classList.remove('active'));
    btn.classList.add('active');
    $('#page-' + btn.dataset.tab).classList.add('active');
    if (btn.dataset.tab === 'overview') renderBoard();
  }));
  $$('.dropdown > .btn').forEach(btn => btn.addEventListener('click', e => {
    e.stopPropagation();
    const dd = btn.closest('.dropdown');
    const open = dd.classList.contains('open');
    $$('.dropdown').forEach(d => d.classList.remove('open'));
    if (!open) dd.classList.add('open');
  }));
  document.addEventListener('click', () => $$('.dropdown').forEach(d => d.classList.remove('open')));
  $$('.menu button').forEach(btn => btn.addEventListener('click', () => { $$('.dropdown').forEach(d => d.classList.remove('open')); doExport(btn.dataset.act); }));
  window.oppm.onMenu(ev => {
    if (ev === 'print-begin') { renderBoard(); document.body.classList.add('print-mode'); }
    else if (ev === 'print-end') document.body.classList.remove('print-mode');
    else if (ev === 'menu-export-png') doExport('png');
    else if (ev === 'menu-export-pdf') doExport('pdf');
    else if (ev === 'menu-export-csv') doExport('csv');
    else if (ev === 'menu-save-json') doExport('json');
    else if (ev === 'menu-open-json') doExport('open');
    else if (ev === 'menu-clear') doExport('clear');
    else if (ev === 'menu-demo') doExport('demo');
  });
}
init();
