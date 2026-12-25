const { contextBridge, ipcRenderer } = require('electron');
const fs = require('fs');
const os = require('os');
const path = require('path');

contextBridge.exposeInMainWorld('oppm', {
  loadProject: () => ipcRenderer.invoke('load-project'),
  saveProject: (json) => ipcRenderer.invoke('save-project', json),
  saveExport: (payload) => ipcRenderer.invoke('save-export', payload),
  openJsonDialog: () => ipcRenderer.invoke('open-json-dialog'),
  pickImageDialog: () => ipcRenderer.invoke('pick-image-dialog'),
  printToPdf: (name) => ipcRenderer.invoke('print-to-pdf', name),
  ocrImage: (filePath) => ipcRenderer.invoke('ocr-image', filePath),
  readFileAsDataURL: (p) => {
    try {
      const mime = p.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
      return 'data:' + mime + ';base64,' + fs.readFileSync(p).toString('base64');
    } catch (e) { return ''; }
  },
  tempDir: () => os.tmpdir(),
  onMenu: (cb) => {
    for (const ev of ['menu-open-json', 'menu-save-json', 'menu-export-png', 'menu-export-pdf', 'menu-export-csv', 'menu-clear', 'menu-demo', 'print-begin', 'print-end']) {
      ipcRenderer.on(ev, () => cb(ev));
    }
  }
});
