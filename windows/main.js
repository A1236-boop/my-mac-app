const { app, BrowserWindow, Menu, ipcMain, dialog, shell } = require('electron');
const path = require('path');
const fs = require('fs');

let mainWindow = null;
const APP_VERSION = '1.0.1';

function dataDir() {
  const d = path.join(app.getPath('appData'), '一页纸项目管理');
  if (!fs.existsSync(d)) fs.mkdirSync(d, { recursive: true });
  return d;
}
function dataFile() { return path.join(dataDir(), 'project.json'); }

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1400,
    height: 900,
    minWidth: 1180,
    minHeight: 760,
    title: `一页纸项目管理 · OPPM Studio v${APP_VERSION}`,
    backgroundColor: '#f2f5f8',
    icon: path.join(__dirname, 'assets', 'app.ico'),
    webPreferences: {
      preload: path.join(__dirname, 'renderer', 'preload.js'),
      contextIsolation: true,
      nodeIntegration: false,
      sandbox: false,
      spellcheck: false
    }
  });
  mainWindow.loadFile(path.join(__dirname, 'renderer', 'index.html'));
  mainWindow.setMenuBarVisibility(true);
}

function buildMenu() {
  const template = [
    {
      label: '文件',
      submenu: [
        { label: '打开工程文件…', accelerator: 'CmdOrCtrl+O', click: () => mainWindow.webContents.send('menu-open-json') },
        { label: '保存工程文件…', accelerator: 'CmdOrCtrl+S', click: () => mainWindow.webContents.send('menu-save-json') },
        { type: 'separator' },
        { label: '导出一页纸高清 PNG…', accelerator: 'CmdOrCtrl+E', click: () => mainWindow.webContents.send('menu-export-png') },
        { label: '导出 PDF…', click: () => mainWindow.webContents.send('menu-export-pdf') },
        { label: '导出明细 CSV…', click: () => mainWindow.webContents.send('menu-export-csv') },
        { type: 'separator' },
        { label: '清空为空白模板', click: () => mainWindow.webContents.send('menu-clear') },
        { label: '恢复演示数据', click: () => mainWindow.webContents.send('menu-demo') },
        { type: 'separator' },
        { role: 'quit', label: '退出' }
      ]
    },
    { label: '编辑', submenu: [
      { role: 'undo', label: '撤销' }, { role: 'redo', label: '重做' },
      { type: 'separator' }, { role: 'cut', label: '剪切' }, { role: 'copy', label: '复制' },
      { role: 'paste', label: '粘贴' }, { role: 'selectAll', label: '全选' }
    ]},
    { label: '视图', submenu: [
      { role: 'reload', label: '重新加载' }, { role: 'toggleDevTools', label: '开发者工具' },
      { type: 'separator' }, { role: 'resetZoom', label: '实际大小' },
      { role: 'zoomIn', label: '放大' }, { role: 'zoomOut', label: '缩小' }
    ]},
    { label: '帮助', submenu: [
      { label: '关于一页纸项目管理', click: () => dialog.showMessageBox(mainWindow, {
        type: 'info', title: '关于',
        message: `一页纸项目管理 · OPPM Studio v${APP_VERSION}`,
        detail: '人工录入或上传图片，自动生成一页纸图表并导出。\n所有数据与识别均在本机完成，不联网、不上传。'
      }) }
    ]}
  ];
  Menu.setApplicationMenu(Menu.buildFromTemplate(template));
}

app.whenReady().then(() => {
  createWindow();
  buildMenu();
  app.on('activate', () => { if (BrowserWindow.getAllWindows().length === 0) createWindow(); });
});
app.on('window-all-closed', () => { if (process.platform !== 'darwin') app.quit(); });

// 本地工程读写
ipcMain.handle('load-project', () => {
  try {
    if (fs.existsSync(dataFile())) return fs.readFileSync(dataFile(), 'utf8');
  } catch (e) { console.error('load-project', e); }
  return null;
});
ipcMain.handle('save-project', (_e, json) => {
  try { fs.writeFileSync(dataFile(), json, 'utf8'); return true; }
  catch (e) { console.error('save-project', e); return false; }
});

// 保存导出文件
ipcMain.handle('save-export', async (_e, { defaultName, ext, buffer }) => {
  const filters = ext === 'png' ? [{ name: 'PNG 图片', extensions: ['png'] }]
    : ext === 'pdf' ? [{ name: 'PDF 文档', extensions: ['pdf'] }]
    : ext === 'csv' ? [{ name: 'CSV 表格（Excel 可打开）', extensions: ['csv'] }]
    : [{ name: '工程文件', extensions: ['json'] }];
  const r = await dialog.showSaveDialog(mainWindow, {
    title: '选择保存位置', defaultPath: path.join(app.getPath('documents'), defaultName), filters
  });
  if (r.canceled) return { ok: false, canceled: true };
  try {
    fs.writeFileSync(r.filePath, Buffer.from(buffer));
    shell.showItemInFolder(r.filePath);
    return { ok: true, filePath: r.filePath };
  } catch (e) { return { ok: false, error: e.message }; }
});

ipcMain.handle('open-json-dialog', async () => {
  const r = await dialog.showOpenDialog(mainWindow, {
    title: '选择工程文件', properties: ['openFile'],
    filters: [{ name: '工程文件', extensions: ['json'] }]
  });
  if (r.canceled || !r.filePaths.length) return null;
  try { return fs.readFileSync(r.filePaths[0], 'utf8'); } catch (e) { return null; }
});

ipcMain.handle('pick-image-dialog', async () => {
  const r = await dialog.showOpenDialog(mainWindow, {
    title: '选择要识别的图片', properties: ['openFile'],
    filters: [{ name: '图片文件', extensions: ['png', 'jpg', 'jpeg', 'bmp', 'webp', 'tif', 'tiff'] }]
  });
  if (r.canceled || !r.filePaths.length) return null;
  const p = r.filePaths[0];
  try {
    return { path: p, name: path.basename(p), mime: p.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg',
             data: 'data:' + (p.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg') + ';base64,' + fs.readFileSync(p).toString('base64') };
  } catch (e) { return null; }
});

ipcMain.handle('print-to-pdf', async (_e, defaultName) => {
  try {
    await mainWindow.webContents.send('print-begin');
    await new Promise(r => setTimeout(r, 250));
    const buf = await mainWindow.webContents.printToPDF({
      landscape: true, displayHeaderFooter: false, printBackground: true,
      marginType: 'none', pageSize: 'A3', preferCSSPageSize: false
    });
    await mainWindow.webContents.send('print-end');
    const r = await dialog.showSaveDialog(mainWindow, {
      title: '导出 PDF', defaultPath: path.join(app.getPath('documents'), defaultName),
      filters: [{ name: 'PDF 文档', extensions: ['pdf'] }]
    });
    if (r.canceled) return { ok: false, canceled: true };
    fs.writeFileSync(r.filePath, buf);
    shell.showItemInFolder(r.filePath);
    return { ok: true, filePath: r.filePath };
  } catch (e) {
    await mainWindow.webContents.send('print-end');
    return { ok: false, error: e.message };
  }
});

// 离线中文 OCR（Tesseract.js + 随包 chi_sim 语言包）
ipcMain.handle('ocr-image', async (_e, filePath) => {
  const { createWorker } = require('tesseract.js');
  const langPath = app.isPackaged ? process.resourcesPath : path.join(__dirname, 'assets');
  // 安装目录（Program Files）只读，缓存必须写到用户可写目录，否则首次识别会失败
  const cachePath = app.getPath('userData');
  const worker = await createWorker('chi_sim', 1, {
    langPath, cachePath, gzip: true, logger: () => {}
  });
  try {
    const { data } = await worker.recognize(filePath);
    return { text: data.text || '', confidence: data.confidence || 0 };
  } finally {
    await worker.terminate();
  }
});
