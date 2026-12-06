(function () {
  var DIR = document.body.getAttribute('data-dir') || '';
  var CAN_UPLOAD = document.body.getAttribute('data-upload') === '1';
  var CAN_DELETE = document.body.getAttribute('data-delete') === '1';

  function $(sel) { return document.querySelector(sel); }
  function $$(sel) { return Array.prototype.slice.call(document.querySelectorAll(sel)); }
  function el(tag, cls) { var n = document.createElement(tag); if (cls) n.className = cls; return n; }
  function enc(s) { return encodeURIComponent(s); }

  var toastTimer = null;
  function toast(msg) {
    var t = $('#toast');
    if (!t) return;
    t.textContent = msg;
    t.classList.add('on');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { t.classList.remove('on'); }, 2400);
  }

  /* ---------- clipboard (HTTP 局域网兼容) ---------- */
  function legacyCopy(text) {
    var ta = document.createElement('textarea');
    ta.value = text;
    ta.setAttribute('contenteditable', 'true');
    ta.style.position = 'fixed';
    ta.style.top = '0';
    ta.style.left = '0';
    ta.style.width = '2px';
    ta.style.height = '2px';
    ta.style.padding = '0';
    ta.style.border = 'none';
    ta.style.opacity = '0';
    ta.style.fontSize = '16px';
    document.body.appendChild(ta);
    var ok = false;
    try {
      ta.focus();
      ta.select();
      ta.setSelectionRange(0, text.length);
      ok = document.execCommand('copy');
    } catch (err) { ok = false; }
    document.body.removeChild(ta);
    return ok;
  }

  function manualCopy(text) {
    openModal(
      '<h3>请手动复制</h3><p>当前浏览器不允许自动写入剪贴板，请长按下方文字选择“拷贝”。</p>' +
      '<textarea id="manual-copy" spellcheck="false"></textarea>' +
      '<div class="foot"><button class="btn ghost" data-cancel>关闭</button></div>',
      null
    );
    var ta = $('#manual-copy');
    if (ta) {
      ta.value = text;
      setTimeout(function () {
        ta.focus(); ta.select(); ta.setSelectionRange(0, text.length);
      }, 60);
    }
  }

  function copyText(text, okMsg) {
    var msg = okMsg || '已复制';
    if (navigator.clipboard && window.isSecureContext) {
      navigator.clipboard.writeText(text).then(function () {
        toast(msg);
      }).catch(function () {
        if (legacyCopy(text)) toast(msg); else manualCopy(text);
      });
      return;
    }
    if (legacyCopy(text)) toast(msg); else manualCopy(text);
  }

  /* ---------- modal helpers ---------- */
  var modal = $('#modal');

  function openModal(html, onOk) {
    modal.innerHTML = '';
    var box = el('div', 'dialog');
    box.innerHTML = html;
    modal.appendChild(box);
    modal.classList.add('on');
    var input = box.querySelector('input');
    if (input) { setTimeout(function () { input.focus(); input.select(); }, 30); }
    var ok = box.querySelector('[data-ok]');
    var cancel = box.querySelector('[data-cancel]');
    function close() {
      modal.classList.remove('on');
      modal.innerHTML = '';
      document.removeEventListener('keydown', onKey);
    }
    function submit() { var v = input ? input.value : ''; close(); if (onOk) onOk(v); }
    function onKey(e) {
      if (e.key === 'Escape') { e.preventDefault(); close(); }
    }
    if (ok) ok.addEventListener('click', submit);
    if (cancel) cancel.addEventListener('click', close);
    box.addEventListener('keydown', function (e) {
      if (e.key === 'Enter' && e.target.tagName !== 'TEXTAREA') { e.preventDefault(); submit(); }
      if (e.key === 'Escape') { e.preventDefault(); close(); }
    });
    document.addEventListener('keydown', onKey);
    modal.addEventListener('click', function (e) { if (e.target === modal) close(); });
  }

  function confirmModal(title, message, okLabel, danger, onOk) {
    openModal(
      '<h3>' + title + '</h3><p>' + message + '</p>' +
      '<div class="foot"><button class="btn" data-cancel>取消</button>' +
      '<button class="btn ' + (danger ? 'danger' : 'primary') + '" data-ok>' + okLabel + '</button></div>',
      onOk
    );
  }

  function prettySize(bytes) {
    bytes = Number(bytes) || 0;
    if (bytes <= 0) return '0 B';
    var units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var i = 0, v = bytes;
    while (v >= 1024 && i < units.length - 1) { v /= 1024; i++; }
    return (i === 0 ? v : (v >= 100 ? v.toFixed(0) : v.toFixed(1))) + ' ' + units[i];
  }

  /* ---------- 文件列表：选择 / 排序 / 批量 ---------- */
  var table = document.querySelector('table');
  var tbody = table ? table.querySelector('tbody') : null;
  var pickAll = $('#pick-all');
  var selbar = null;

  function rows() { return tbody ? $$('tbody tr') : []; }
  function visibleRows() {
    return rows().filter(function (r) { return r.style.display !== 'none'; });
  }
  function rowPick(r) { return r.querySelector('.pick'); }
  function pickedRows() { return rows().filter(function (r) { return rowPick(r) && rowPick(r).checked; }); }

  function buildSelbar() {
    if (selbar) return selbar;
    selbar = el('div');
    selbar.id = 'selbar';
    selbar.innerHTML =
      '<div class="box">' +
      '<span class="n"><b>0</b> 项<em></em></span>' +
      '<span class="spacer"></span>' +
      '<button class="btn primary" data-batchdl>' +
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 4.5v10"/><path d="M8 11l4 3.5 4-3.5"/><path d="M5 18.5h14"/></svg>' +
      '下载</button>' +
      (CAN_DELETE ? '<button class="btn danger" data-batchdel>删除</button>' : '') +
      '<button class="btn close" data-clear aria-label="取消选择">' +
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M6 6l12 12M18 6L6 18"/></svg>' +
      '</button></div>';
    document.body.appendChild(selbar);
    selbar.querySelector('[data-batchdl]').addEventListener('click', batchDownload);
    var del = selbar.querySelector('[data-batchdel]');
    if (del) del.addEventListener('click', batchDelete);
    selbar.querySelector('[data-clear]').addEventListener('click', clearSelection);
    return selbar;
  }

  function syncSelection() {
    var picked = pickedRows();
    var all = visibleRows();
    var n = picked.length;

    if (pickAll) {
      pickAll.checked = n > 0 && n === all.length;
      pickAll.indeterminate = n > 0 && n < all.length;
      pickAll.disabled = all.length === 0;
    }

    rows().forEach(function (r) {
      var p = rowPick(r);
      if (!p) return;
      r.classList.toggle('picked', p.checked);
      // 同时用类名标记，避免部分浏览器在离屏/后台时 :checked 样式不刷新
      p.classList.toggle('on', p.checked);
    });

    var bar = buildSelbar();
    if (n > 0) {
      var bytes = picked.reduce(function (sum, r) { return sum + (Number(r.getAttribute('data-size')) || 0); }, 0);
      bar.querySelector('.n b').textContent = n;
      var em = bar.querySelector('.n em');
      em.textContent = bytes > 0 ? prettySize(bytes) : '';
      bar.classList.add('on');
    } else {
      bar.classList.remove('on');
    }
    updateCount();
  }

  function clearSelection() {
    rows().forEach(function (r) { var p = rowPick(r); if (p) p.checked = false; });
    lastPickedIndex = -1;
    syncSelection();
  }

  var lastPickedIndex = -1;

  function initSelection() {
    if (!tbody) return;
    rows().forEach(function (r, index) {
      var p = rowPick(r);
      if (!p) return;
      p.addEventListener('click', function (e) {
        if (e.shiftKey && lastPickedIndex >= 0) {
          e.preventDefault();
          var vis = visibleRows();
          var from = vis.indexOf(rows()[lastPickedIndex]);
          var to = vis.indexOf(r);
          if (from >= 0 && to >= 0) {
            var lo = Math.min(from, to), hi = Math.max(from, to);
            var target = p.checked;
            for (var i = lo; i <= hi; i++) {
              var q = rowPick(vis[i]);
              if (q) q.checked = target;
            }
          }
        }
        lastPickedIndex = index;
        syncSelection();
      });
      // 点整格也能勾选，扩大点击区域
      var cell = r.querySelector('td.sel');
      if (cell) {
        cell.addEventListener('click', function (e) {
          if (e.target === p) return;
          p.checked = !p.checked;
          lastPickedIndex = index;
          syncSelection();
        });
      }
    });

    if (pickAll) {
      pickAll.addEventListener('change', function () {
        var on = pickAll.checked;
        visibleRows().forEach(function (r) { var p = rowPick(r); if (p) p.checked = on; });
        lastPickedIndex = -1;
        syncSelection();
      });
    }
  }

  function zipUrl(names) {
    return '/api/zip?dir=' + enc(DIR) + (names && names.length ? '&names=' + enc(JSON.stringify(names)) : '');
  }

  /* 用隐藏 iframe 触发下载：页面不跳走，浏览器按 Content-Disposition 保存 */
  function startDownload(url) {
    var frame = el('iframe');
    frame.style.display = 'none';
    frame.src = url;
    document.body.appendChild(frame);
    setTimeout(function () { if (frame.parentNode) frame.parentNode.removeChild(frame); }, 120000);
  }

  function batchDownload() {
    var picked = pickedRows();
    if (!picked.length) return;
    var names = picked.map(function (r) { return r.getAttribute('data-path'); });
    toast(picked.length === 1 ? '正在下载…' : '正在打包 ' + picked.length + ' 项，稍候…');
    startDownload(zipUrl(names));
  }

  function batchDelete() {
    var picked = pickedRows();
    if (!picked.length) return;
    var names = picked.map(function (r) { return r.getAttribute('data-path'); });
    confirmModal(
      '删除 ' + names.length + ' 个项目',
      '删除后无法撤销，确定继续吗？',
      '删除', true,
      function () {
        var left = names.length;
        var failed = 0;
        names.forEach(function (path) {
          fetch('/api/delete', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ path: path })
          }).then(function (r) { return r.json(); }).then(function (res) {
            if (!res.ok) failed++;
          }).catch(function () { failed++; }).then(function () {
            if (--left === 0) {
              if (failed) toast(failed + ' 项删除失败');
              else toast('已删除 ' + names.length + ' 项');
              setTimeout(function () { location.reload(); }, failed ? 900 : 400);
            }
          });
        });
      }
    );
  }

  /* ---------- 排序 ---------- */
  var sortKey = null, sortAsc = true;

  function sortRows(key) {
    if (!tbody) return;
    if (sortKey === key) sortAsc = !sortAsc;
    else { sortKey = key; sortAsc = true; }
    var list = rows();
    list.sort(function (a, b) {
      var ad = a.getAttribute('data-isdir') === '1';
      var bd = b.getAttribute('data-isdir') === '1';
      if (ad !== bd) return ad ? -1 : 1; // 文件夹始终在前
      var r;
      if (key === 'name') {
        r = a.getAttribute('data-name').localeCompare(b.getAttribute('data-name'), 'zh-CN', { numeric: true });
      } else {
        r = (Number(a.getAttribute('data-' + key)) || 0) - (Number(b.getAttribute('data-' + key)) || 0);
      }
      return sortAsc ? r : -r;
    });
    list.forEach(function (r) { tbody.appendChild(r); });

    $$('thead th.sortable').forEach(function (th) {
      if (th.getAttribute('data-sort') === key) th.setAttribute('aria-sort', sortAsc ? 'ascending' : 'descending');
      else th.removeAttribute('aria-sort');
    });
    syncSelection();
  }

  function initSort() {
    $$('thead th.sortable').forEach(function (th) {
      th.addEventListener('click', function () { sortRows(th.getAttribute('data-sort')); });
      th.setAttribute('tabindex', '0');
      th.setAttribute('role', 'button');
      th.addEventListener('keydown', function (e) {
        if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); sortRows(th.getAttribute('data-sort')); }
      });
    });
  }

  /* ---------- filter ---------- */
  var search = $('#filter');

  function updateCount() {
    var c = $('#count');
    if (!c) return;
    var q = search ? search.value.trim() : '';
    var vis = visibleRows().length;
    if (q) c.textContent = vis + ' 项匹配';
    else c.textContent = (vis || rows().length) + ' 个项目';
  }

  function applyFilter() {
    if (!search) return;
    var q = search.value.trim().toLowerCase();
    rows().forEach(function (row) {
      var name = row.getAttribute('data-name') || '';
      var hit = !q || name.toLowerCase().indexOf(q) >= 0;
      row.style.display = hit ? '' : 'none';
    });
    updateCount();
    syncSelection();
  }

  if (search) {
    search.addEventListener('input', applyFilter);
    search.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') { search.value = ''; applyFilter(); search.blur(); }
    });
  }

  initSelection();
  initSort();

  /* ---------- 上传 ---------- */
  var queue = [];
  var inFlight = 0;
  var pending = 0;
  var total = 0;
  var done = 0;
  var failedCount = 0;
  var reloading = false;

  function scheduleReload() {
    if (reloading) return;
    reloading = true;
    try { sessionStorage.setItem('ezshare-scroll', String(window.scrollY)); } catch (e) {}
    setTimeout(function () { location.reload(); }, 800);
  }

  function dockEnsure() {
    var dock = $('#dock');
    if (dock) dock.classList.add('on');
    if (!dock || dock.querySelector('.head')) return;
    var head = el('div', 'head');
    head.innerHTML = '<span class="h"></span><span class="spacer"></span>';
    dock.insertBefore(head, dock.firstChild);
  }

  function dockHead() {
    var h = $('#dock .head .h');
    if (!h) return;
    if (pending > 0) h.textContent = '正在上传 ' + Math.min(done + 1, total) + '/' + total;
    else if (failedCount > 0) h.textContent = done + ' 个完成 · ' + failedCount + ' 个失败';
    else h.textContent = '上传完成';
  }

  function uploadOne(file, finished) {
    var item = el('div', 'up');
    var title = el('div', 't');
    var name = el('b'); name.textContent = file.name;
    var pct = el('span'); pct.textContent = '0%';
    title.appendChild(name); title.appendChild(pct);
    var bar = el('div', 'bar');
    var fill = el('i'); bar.appendChild(fill);
    item.appendChild(title); item.appendChild(bar);
    $('#dock-list').appendChild(item);

    var url = '/api/upload?dir=' + enc(DIR) + '&name=' + enc(file.name);

    function send() {
      item.classList.remove('fail');
      pct.textContent = '0%';
      fill.style.background = '';
      fill.style.width = '0%';
      var xhr = new XMLHttpRequest();
      xhr.open('PUT', url, true);

      xhr.upload.onprogress = function (e) {
        if (!e.lengthComputable) return;
        var p = Math.round((e.loaded / e.total) * 100);
        pct.textContent = p + '%';
        fill.style.width = p + '%';
      };
      function fail(text) {
        failedCount++;
        pct.textContent = text;
        fill.style.background = '#e5484d';
        fill.style.width = '100%';
        if (!item.querySelector('.retry')) {
          var retry = el('span', 'retry');
          retry.textContent = '重试';
          retry.addEventListener('click', function () {
            retry.parentNode.removeChild(retry);
            failedCount--;
            pending++;
            dockHead();
            send();
          });
          title.appendChild(retry);
        }
        dockHead();
      }
      xhr.onload = function () {
        if (xhr.status >= 200 && xhr.status < 300) {
          done++;
          pct.textContent = '完成';
          fill.style.width = '100%';
          setTimeout(function () { if (item.parentNode) item.parentNode.removeChild(item); }, 1400);
        } else {
          fail('失败');
        }
        dockHead();
        finished();
      };
      xhr.onerror = function () {
        fail('网络中断');
        finished();
      };
      xhr.send(file);
    }

    send();
  }

  function pump() {
    while (inFlight < 2 && queue.length) {
      var file = queue.shift();
      inFlight++;
      uploadOne(file, function () {
        inFlight--;
        pending--;
        if (pending <= 0) {
          dockHead();
          if (done > 0) scheduleReload();
          else {
            setTimeout(function () {
              var dock = $('#dock');
              if (dock && !dock.querySelector('.up')) dock.classList.remove('on');
            }, 2600);
          }
        }
        pump();
      });
    }
  }

  function enqueue(files) {
    if (!CAN_UPLOAD) { toast('当前未开启上传'); return; }
    if (!files || !files.length) return;
    dockEnsure();
    var list = Array.prototype.slice.call(files);
    total += list.length;
    pending += list.length;
    for (var i = 0; i < list.length; i++) queue.push(list[i]);
    dockHead();
    pump();
  }

  /* ---------- buttons ---------- */
  var picker = $('#picker');
  var btnUpload = $('#btn-upload');
  if (picker) {
    $$('#btn-upload, [data-upload-trigger]').forEach(function (btn) {
      btn.addEventListener('click', function () { picker.click(); });
    });
    picker.addEventListener('change', function () {
      enqueue(picker.files);
      picker.value = '';
    });
  } else if (btnUpload) {
    btnUpload.addEventListener('click', function () { toast('当前未开启上传'); });
  }

  var btnMkdir = $('#btn-mkdir');
  if (btnMkdir) {
    btnMkdir.addEventListener('click', function () {
      openModal('<h3>新建文件夹</h3><p>在当前目录中创建</p><input type="text" placeholder="文件夹名称">' +
        '<div class="foot"><button class="btn" data-cancel>取消</button><button class="btn primary" data-ok>创建</button></div>',
        function (value) {
          var name = (value || '').trim();
          if (!name) return;
          fetch('/api/mkdir', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ dir: DIR, name: name })
          }).then(function (r) { return r.json(); }).then(function (res) {
            if (res.ok) location.reload(); else toast(res.error || '创建失败');
          });
        });
    });
  }

  var btnZipAll = $('#btn-zip-dir');
  if (btnZipAll) {
    btnZipAll.addEventListener('click', function () {
      toast('正在打包当前目录，稍候…');
      startDownload(zipUrl([]));
    });
  }

  /* ---------- 行内操作 ---------- */
  document.addEventListener('click', function (e) {
    var zip = e.target.closest('[data-zip]');
    if (zip) {
      e.preventDefault();
      toast('正在打包，稍候…');
      startDownload(zipUrl([zip.getAttribute('data-zip')]));
      return;
    }

    var del = e.target.closest('[data-del]');
    if (del) {
      e.preventDefault();
      var path = del.getAttribute('data-del');
      var name = del.getAttribute('data-name-text') || path;
      var isDir = del.getAttribute('data-isdir') === '1';
      confirmModal(
        '删除' + (isDir ? '文件夹' : '文件'),
        name.replace(/&/g, '&amp;').replace(/</g, '&lt;') + '<br>删除后无法撤销。',
        '删除', true,
        function () {
          fetch('/api/delete', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ path: path })
          }).then(function (r) { return r.json(); }).then(function (res) {
            if (res.ok) location.reload(); else toast(res.error || '删除失败');
          });
        }
      );
      return;
    }

    var copy = e.target.closest('[data-copy]');
    if (copy) {
      e.preventDefault();
      copyText(copy.getAttribute('data-copy'), '链接已复制');
      return;
    }

    // 复制单个项目的链接：不需要服务端知道自己的地址
    var link = e.target.closest('[data-copylink]');
    if (link) {
      e.preventDefault();
      var p = link.getAttribute('data-copylink');
      var isDirLink = link.getAttribute('data-copydir') === '1';
      var absolute = location.origin + (isDirLink ? '/?path=' : '/download?path=') + enc(p);
      copyText(absolute, isDirLink ? '文件夹链接已复制' : '下载链接已复制');
    }
  });

  /* ---------- drag & drop ---------- */
  if (CAN_UPLOAD) {
    var overlay = $('#drop');
    var depth = 0;
    window.addEventListener('dragenter', function (e) {
      e.preventDefault(); depth++; if (overlay) overlay.classList.add('on');
    });
    window.addEventListener('dragover', function (e) { e.preventDefault(); });
    window.addEventListener('dragleave', function (e) {
      e.preventDefault(); depth--; if (depth <= 0 && overlay) { overlay.classList.remove('on'); depth = 0; }
    });
    window.addEventListener('drop', function (e) {
      e.preventDefault();
      depth = 0;
      if (overlay) overlay.classList.remove('on');
      var files = e.dataTransfer && e.dataTransfer.files;
      if (!files || !files.length) return;
      enqueue(files);
    });
  }

  /* ---------- 键盘 ---------- */
  document.addEventListener('keydown', function (e) {
    var tag = (e.target.tagName || '').toLowerCase();
    var typing = tag === 'input' || tag === 'textarea' || e.target.isContentEditable;
    if (e.key === '/' && !typing && search) {
      e.preventDefault();
      search.focus();
    }
    if (e.key === 'Escape' && selbar && selbar.classList.contains('on') && !typing) {
      clearSelection();
    }
  });

  /* ---------- 上传后恢复滚动位置 ---------- */
  try {
    var savedY = sessionStorage.getItem('ezshare-scroll');
    if (savedY) {
      sessionStorage.removeItem('ezshare-scroll');
      window.scrollTo(0, Number(savedY));
    }
  } catch (e) {}

  /* ---------- 文本共享 ---------- */
  var textInput = $('#text-input');
  if (textInput) {
    var chars = $('#text-chars');
    textInput.addEventListener('input', function () {
      if (chars) chars.textContent = textInput.value.length + ' 字符';
    });
    textInput.addEventListener('keydown', function (e) {
      if ((e.metaKey || e.ctrlKey) && e.key === 'Enter') { e.preventDefault(); sendText(); }
    });
    var sendBtn = $('#btn-text-send');
    if (sendBtn) sendBtn.addEventListener('click', sendText);
  }

  function sendText() {
    var input = $('#text-input');
    var btn = $('#btn-text-send');
    if (!input || !input.value.trim()) { toast('内容为空'); return; }
    if (btn) btn.disabled = true;
    fetch('/api/texts', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ content: input.value })
    }).then(function (r) { return r.json(); }).then(function (res) {
      if (res.ok) location.reload();
      else { toast(res.error || '发送失败'); if (btn) btn.disabled = false; }
    }).catch(function () {
      toast('网络错误');
      if (btn) btn.disabled = false;
    });
  }

  var textRefresh = $('#btn-text-refresh');
  if (textRefresh) textRefresh.addEventListener('click', function () { location.reload(); });

  document.addEventListener('click', function (e) {
    var tc = e.target.closest('[data-textcopy]');
    if (tc) {
      var host = tc.closest('.snippet');
      var body = host ? host.querySelector('.s-body') : null;
      var visible = body ? body.textContent : '';
      if (visible.length < 20000) {
        copyText(visible, '已复制到剪贴板');
      } else {
        var tid = tc.getAttribute('data-textcopy');
        fetch('/api/text?id=' + enc(tid))
          .then(function (r) { return r.json(); })
          .then(function (res) {
            if (res.ok) copyText(res.content, '已复制到剪贴板');
            else toast(res.error || '复制失败');
          })
          .catch(function () { toast('复制失败，请检查网络'); });
      }
      return;
    }
    var tdel = e.target.closest('[data-textdel]');
    if (tdel) {
      var delId = tdel.getAttribute('data-textdel');
      confirmModal('删除文本', '删除后无法恢复。', '删除', true, function () {
        fetch('/api/text/delete', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ id: delId })
        }).then(function (r) { return r.json(); }).then(function (res) {
          if (res.ok) location.reload(); else toast(res.error || '删除失败');
        });
      });
    }
  });

  /* 文本页：条目数变化时自动刷新，别人发来新内容不用手动点 */
  var textCount = $('#text-count');
  if (textCount) {
    var initial = null;
    setInterval(function () {
      if (document.hidden) return;
      if (textInput && document.activeElement === textInput) return;
      fetch('/api/texts').then(function (r) { return r.json(); }).then(function (res) {
        if (!res.ok || !res.items) return;
        if (initial === null) { initial = res.items.length; return; }
        if (res.items.length !== initial) location.reload();
      }).catch(function () {});
    }, 6000);
  }
})();
