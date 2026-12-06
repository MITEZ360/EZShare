import Foundation

/// 内嵌的网页资源（无外部依赖，离线可用）。
enum WebAssets {
    /// 网页品牌标 / 浏览器标签页图标：透明 PNG，随 App 打包（branding/export/brand-web.png）
    static func brandPNG() -> HTTPResponse {
        if let cached = _brandPNG { return cached }
        guard let url = Bundle.main.url(forResource: "brand-web", withExtension: "png"),
              let data = try? Data(contentsOf: url) else { return .empty() }
        let response = HTTPResponse(
            status: 200,
            headers: ["Content-Type": "image/png", "Cache-Control": "public, max-age=86400"],
            body: .data(data)
        )
        _brandPNG = response
        return response
    }
    private static var _brandPNG: HTTPResponse?

    static let css = #"""
*,*::before,*::after{box-sizing:border-box}
:root{
  /* WorkBuddy 风格：近单色灰阶分层 + 单一 teal 强调色。相邻层亮度差很小，靠层次而非描边分区。 */
  --bg:#f7f7f7; --bg2:#f2f2f2; --panel:#ffffff; --panel-soft:#fafafa;
  --text:rgba(0,0,0,.90); --muted:rgba(0,0,0,.50); --hint:rgba(0,0,0,.30);
  --line:#ebebeb; --line-soft:#f2f2f2;
  --accent:#00c29a; --accent-deep:#087866; --accent-soft:rgba(0,194,154,.10);
  --hover:rgba(0,0,0,.04); --active:rgba(0,0,0,.08);
  --shadow:0 1px 2px rgba(0,0,0,.04);
  --radius:16px;
  --ease:cubic-bezier(.4,0,.2,1); --ease-em:cubic-bezier(.2,0,0,1);
}
@media (prefers-color-scheme:dark){
  :root{
    --bg:#1e1e1e; --bg2:#252525; --panel:#252525; --panel-soft:#1a1a1a;
    --text:rgba(255,255,255,.85); --muted:rgba(255,255,255,.50); --hint:rgba(255,255,255,.40);
    --line:#333333; --line-soft:#2c2c2c;
    --accent:#2bd1b3; --accent-deep:#40d1b3; --accent-soft:rgba(43,209,179,.12);
    --hover:rgba(255,255,255,.06); --active:rgba(255,255,255,.10);
    --shadow:0 1px 2px rgba(0,0,0,.24);
  }
}
html,body{margin:0;padding:0}
body{
  font-family:-apple-system,BlinkMacSystemFont,"SF Pro SC","PingFang SC","Helvetica Neue",Arial,sans-serif;
  font-size:14px;line-height:1.57;color:var(--text);background:var(--bg);
  min-height:100vh;-webkit-font-smoothing:antialiased;
}
a{color:inherit;text-decoration:none}
button{font-family:inherit;font-size:inherit;cursor:pointer;border:0;background:none;color:inherit}
input{font-family:inherit;font-size:inherit}
::selection{background:var(--accent-soft)}

/* ---------- top bar ---------- */
.topbar{position:sticky;top:0;z-index:30;background:var(--panel-soft);-webkit-backdrop-filter:saturate(150%) blur(16px);backdrop-filter:saturate(150%) blur(16px)}
.topbar-inner{max-width:1120px;margin:0 auto;padding:13px 22px;display:flex;align-items:center;gap:12px}
.brand{display:flex;align-items:center;gap:10px;min-width:0}
.brand .mark{width:34px;height:34px;flex:none;display:block}
.brand .mark img{width:100%;height:100%;display:block}
.brand .title{font-size:15px;font-weight:600;letter-spacing:0;white-space:nowrap}
.brand .sub{font-size:12px;color:var(--muted);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:36vw}
.spacer{flex:1}
.chip{display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 10px;border-radius:999px;font-size:12px;font-weight:500;background:var(--accent-soft);color:var(--accent-deep);white-space:nowrap}
.chip .dot{width:6px;height:6px;border-radius:50%;background:var(--accent)}
@media (prefers-color-scheme:dark){.chip{color:var(--accent)}}

/* ---------- buttons ---------- */
.btn{display:inline-flex;align-items:center;gap:6px;height:32px;padding:0 12px;border-radius:8px;font-size:13px;font-weight:500;color:var(--text);transition:background 150ms var(--ease),color 150ms var(--ease);white-space:nowrap}
.btn:hover{background:var(--hover)}
.btn:active{background:var(--active)}
.btn.primary{background:var(--accent);color:#fff;font-weight:600}
.btn.primary:hover{background:var(--accent-deep)}
.btn.primary:active{background:var(--accent-deep)}
.btn svg{width:16px;height:16px;stroke:currentColor;fill:none;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.btn.ghost{color:var(--muted)}
.btn.ghost:hover{color:var(--text);background:var(--hover)}
.btn.danger{color:#c0392b}
.btn.danger:hover{background:rgba(192,57,43,.08)}
.btn.icon{display:inline-flex;width:32px;padding:0;justify-content:center}

/* ---------- layout ---------- */
main{max-width:1120px;margin:0 auto;padding:20px 22px 64px}
.crumbs{display:flex;align-items:center;gap:6px;flex-wrap:wrap;font-size:13px;color:var(--muted);margin:2px 0 16px}
.crumbs a{padding:3px 8px;border-radius:8px;transition:background 150ms var(--ease)}
.crumbs a:hover{background:var(--hover);color:var(--text)}
.crumbs .sep{opacity:.4}
.crumbs .current{color:var(--text);font-weight:600}

.panel{background:var(--panel);border-radius:var(--radius);box-shadow:var(--shadow);overflow:hidden}
.toolbar{display:flex;align-items:center;gap:10px;padding:12px 16px;background:var(--panel-soft)}
.search{flex:1;display:flex;align-items:center;gap:8px;height:36px;padding:0 12px;border-radius:10px;background:var(--bg2);transition:box-shadow 150ms var(--ease)}
.search:focus-within{box-shadow:0 0 0 2px var(--accent-soft)}
.search svg{width:16px;height:16px;stroke:var(--muted);fill:none;stroke-width:2;stroke-linecap:round}
.search input{flex:1;border:0;outline:0;background:transparent;color:var(--text);min-width:0}
.search input::placeholder{color:var(--hint)}
.count{font-size:12px;color:var(--muted);white-space:nowrap}

/* ---------- table ---------- */
table{width:100%;border-collapse:collapse}
thead th{font-size:12px;color:var(--muted);font-weight:500;text-align:left;padding:10px 16px;background:var(--panel-soft);white-space:nowrap}
tbody td{padding:9px 16px;border-top:1px solid var(--line-soft);vertical-align:middle}
tbody tr:hover td{background:var(--hover)}
td.name{width:auto}
td.size,td.time{color:var(--muted);font-size:12.5px;white-space:nowrap;font-variant-numeric:tabular-nums}
td.actions{text-align:right;white-space:nowrap;width:1%}
/* 排序：点击表头切换，箭头指示方向 */
th.sortable{cursor:pointer;-webkit-user-select:none;user-select:none;transition:color 130ms var(--ease)}
th.sortable:hover{color:var(--text)}
th.sortable .ind{display:inline-block;width:0;height:0;margin-left:5px;vertical-align:1px;border-left:3.5px solid transparent;border-right:3.5px solid transparent;border-bottom:5px solid currentColor;opacity:0;transition:opacity 130ms var(--ease),transform 150ms var(--ease)}
th[aria-sort="ascending"] .ind{opacity:.9}
th[aria-sort="descending"] .ind{opacity:.9;transform:rotate(180deg)}
th[aria-sort] {color:var(--text)}
/* 移动端在文件名下方补一行大小/时间，避免隐藏列后信息全丢 */
.fsub{display:none;font-size:11.5px;color:var(--muted);margin-top:1px;font-variant-numeric:tabular-nums}
.fsub .tm{white-space:nowrap}

/* ---------- 勾选与批量下载 ---------- */
th.sel,td.sel{width:40px;padding-right:0;padding-left:16px}
.pick{-webkit-appearance:none;appearance:none;width:19px;height:19px;margin:0;border-radius:5px;border:1.5px solid rgba(0,0,0,.20);background:var(--panel);cursor:pointer;position:relative;display:block;flex:none;transition:background 140ms var(--ease),border-color 140ms var(--ease),box-shadow 140ms var(--ease)}
@media (prefers-color-scheme:dark){.pick{border-color:rgba(255,255,255,.26)}}
.pick:hover{border-color:var(--accent)}
.pick:focus-visible{outline:0;box-shadow:0 0 0 3px var(--accent-soft)}
.pick:checked,.pick.on,.pick:indeterminate{background:var(--accent);border-color:var(--accent)}
.pick:checked::after,.pick.on::after{content:"";position:absolute;left:5.5px;top:1.5px;width:5px;height:9px;border:2px solid #fff;border-top:0;border-left:0;transform:rotate(42deg)}
.pick:indeterminate::after{content:"";position:absolute;left:4px;top:7.5px;width:9px;height:2px;border-radius:2px;background:#fff}
tr.picked td{background:var(--accent-soft)}
tr.picked:hover td{background:var(--accent-soft)}
/* 每行的下载按钮：常驻可见、带文字，不再依赖悬停 */
.btn.dl{height:32px;padding:0 12px;border-radius:8px;background:var(--accent-soft);color:var(--accent-deep);font-weight:600;gap:5px}
.btn.dl:hover{background:var(--accent);color:#fff}
.btn.dl:active{background:var(--accent-deep)}
.btn.dl[aria-busy="true"]{opacity:.6;pointer-events:none}
@media (prefers-color-scheme:dark){.btn.dl{color:var(--accent)}.btn.dl:hover{color:#fff}}
/* 次级操作（复制链接 / 删除）仍在悬停时出现，移动端常驻 */
#selbar{position:fixed;left:0;right:0;bottom:22px;z-index:70;display:flex;justify-content:center;padding:0 12px;opacity:0;pointer-events:none;transition:opacity 150ms var(--ease)}
#selbar.on{opacity:1}
#selbar .box{display:flex;align-items:center;gap:8px;padding:8px 10px 8px 16px;border-radius:16px;background:var(--panel);box-shadow:0 10px 30px rgba(0,0,0,.18);pointer-events:auto;transform:translateY(12px);transition:transform 200ms var(--ease-em)}
#selbar.on .box{transform:none}
#selbar .n{font-size:13px;font-weight:600;white-space:nowrap}
#selbar .n em{font-style:normal;color:var(--muted);font-weight:500;margin-left:4px}
#selbar .btn{height:34px}
#selbar .close{width:34px;padding:0;justify-content:center;color:var(--muted)}
@media (max-width:720px){
  #selbar{bottom:14px;padding:0 10px}
  #selbar .box{width:100%;justify-content:space-between;padding-left:14px}
  #selbar .n{font-size:12.5px}
  th.sel,td.sel{padding-left:12px;width:36px}
}
.rowlink{display:flex;align-items:center;gap:12px;min-width:0}
.rowlink .meta{display:flex;flex-direction:column;min-width:0}
/* 文件类型徽标：只作用于列表行，避免和按钮的 .icon 变体冲突（曾把按钮变成块级导致行高撑到 115px） */
.rowlink .icon{width:32px;height:32px;border-radius:10px;flex:none;display:grid;place-items:center;background:var(--bg2);color:var(--muted)}
.rowlink .icon svg{width:17px;height:17px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}
.rowlink .icon.folder{background:var(--accent-soft);color:var(--accent-deep)}
@media (prefers-color-scheme:dark){.rowlink .icon.folder{color:var(--accent)}}
.fname{font-weight:500;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.fname:hover{color:var(--accent-deep)}
.act{opacity:0;transition:opacity 150ms var(--ease)}
tr:hover .act{opacity:1}
@media (max-width:720px){
  td.time,th.time{display:none}
  td.size,th.size{display:none}
  /* 窄屏下大小与时间各占一行：横排会在日期中间硬折行，看着像排坏了 */
  .fsub{display:flex;flex-direction:column;line-height:1.35}
  thead th{padding-top:8px;padding-bottom:8px}
  tbody td{padding-top:10px;padding-bottom:10px}
  thead th,tbody td{padding-left:12px;padding-right:12px}
  .act{opacity:1}
  .btn.icon{width:36px;height:36px}
  /* 小屏只保留主按钮文字，其余收成图标，避免工具栏挤成两行 */
  .toolbar .btn .lbl{display:none}
  .toolbar .btn.primary .lbl,.toolbar .btn.dl .lbl{display:inline}
  .brand .sub{display:none}
  .topbar .chip{display:none}
  .topbar-inner{padding:11px 14px;gap:8px}
  main{padding:16px 12px 80px}
  .toolbar{flex-wrap:wrap;gap:8px;padding:10px 12px}
  .toolbar .search{flex:1 1 100%;order:-1}
  .toolbar .count{flex:1;min-width:0}
  .btn{height:34px;padding:0 13px}
  #dock{left:12px;right:12px;width:auto}
  /* 手机上没有悬停，行内按钮给足点击区域 */
  td.actions .btn.icon{width:34px;height:34px}
  td.actions{gap:2px}
}
.empty{padding:64px 20px;text-align:center;color:var(--muted)}
.empty svg{width:44px;height:44px;stroke:currentColor;fill:none;stroke-width:1.3;opacity:.5}
.empty h3{margin:14px 0 4px;font-size:15px;color:var(--text);font-weight:600}
.empty p{margin:0;font-size:13px}

/* ---------- footer ---------- */
footer{max-width:1120px;margin:0 auto;padding:0 22px 40px;color:var(--muted);font-size:12px;display:flex;gap:8px;align-items:center;justify-content:center}
footer .dot{width:4px;height:4px;border-radius:50%;background:currentColor;opacity:.4}

/* ---------- upload dock ---------- */
#dock{position:fixed;right:20px;bottom:20px;width:320px;display:none;flex-direction:column;gap:8px;z-index:60}
#dock.on{display:flex}
#dock .head{display:flex;align-items:center;gap:8px;padding:0 4px;font-size:11.5px;color:var(--muted);font-weight:500}
#dock .head .spacer{flex:1}
#dock .head a{color:var(--accent-deep);cursor:pointer}
@media (prefers-color-scheme:dark){#dock .head a{color:var(--accent)}}
.up{background:var(--panel);border-radius:14px;box-shadow:0 6px 24px rgba(0,0,0,.08);padding:12px 14px;font-size:12.5px}
.up .t{display:flex;justify-content:space-between;gap:10px;margin-bottom:8px;align-items:center}
.up .t b{font-weight:600;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.up .t span{color:var(--muted);flex:none;font-variant-numeric:tabular-nums}
.up .retry{color:var(--accent-deep);font-weight:600;cursor:pointer;flex:none;margin-left:8px;white-space:nowrap}
@media (prefers-color-scheme:dark){.up .retry{color:var(--accent)}}
.bar{height:5px;border-radius:99px;background:var(--bg2);overflow:hidden}
.bar i{display:block;height:100%;width:0;border-radius:99px;background:var(--accent);transition:width 200ms var(--ease)}

/* ---------- drop overlay ---------- */
#drop{position:fixed;inset:0;z-index:80;display:none;place-items:center;background:var(--hover);-webkit-backdrop-filter:blur(6px);backdrop-filter:blur(6px)}
#drop.on{display:grid}
#drop .zone{width:min(520px,84vw);padding:52px 24px;border-radius:24px;background:var(--panel);box-shadow:0 16px 40px rgba(0,0,0,.16);text-align:center}
#drop h2{margin:0 0 6px;font-size:18px}
#drop p{margin:0;color:var(--muted);font-size:13px}

/* ---------- modal ---------- */
#modal{position:fixed;inset:0;z-index:90;display:none;place-items:center;background:rgba(0,0,0,.32)}
#modal.on{display:grid}
.dialog{width:min(400px,88vw);background:var(--panel);border-radius:24px;box-shadow:0 16px 40px rgba(0,0,0,.20);padding:24px}
.dialog h3{margin:0 0 6px;font-size:15px;font-weight:600}
.dialog p{margin:0 0 16px;color:var(--muted);font-size:13px;word-break:break-all}
.dialog input{width:100%;height:38px;padding:0 12px;border-radius:10px;border:0;background:var(--bg2);color:var(--text);outline:0}
.dialog input:focus{box-shadow:0 0 0 2px var(--accent-soft)}
.dialog textarea{width:100%;height:150px;resize:vertical;padding:12px;border-radius:10px;border:0;background:var(--bg2);color:var(--text);font:inherit;font-size:13px;line-height:1.57;outline:0;-webkit-user-select:text;user-select:text}
.dialog textarea:focus{box-shadow:0 0 0 2px var(--accent-soft)}
.dialog .foot{display:flex;justify-content:flex-end;gap:8px;margin-top:20px}

/* ---------- toast ---------- */
#toast{position:fixed;left:50%;bottom:28px;transform:translate(-50%,8px);z-index:100;opacity:0;pointer-events:none;transition:opacity 150ms var(--ease),transform 200ms var(--ease-em);background:var(--panel);color:var(--text);font-size:13px;padding:10px 16px;border-radius:12px;box-shadow:0 8px 24px rgba(0,0,0,.12)}
#toast.on{opacity:1;transform:translate(-50%,0)}

/* ---------- login ---------- */
.login-wrap{min-height:100vh;display:grid;place-items:center;padding:24px}
.login{width:min(380px,92vw);background:var(--panel);border-radius:24px;box-shadow:0 16px 40px rgba(0,0,0,.10);padding:32px}
.login .mark{width:46px;height:46px;display:block;margin-bottom:20px}
.login .mark img{width:100%;height:100%;display:block}
.login h1{margin:0 0 4px;font-size:18px;font-weight:600}
.login p{margin:0 0 22px;color:var(--muted);font-size:13px}
.login input{width:100%;height:44px;padding:0 14px;border-radius:10px;border:0;background:var(--bg2);color:var(--text);outline:0;font-size:15px;letter-spacing:.3em;text-align:center}
.login input:focus{box-shadow:0 0 0 2px var(--accent-soft)}
.login .err{margin:10px 0 0;color:#c0392b;font-size:12.5px}
.login button{width:100%;height:42px;margin-top:16px;border-radius:10px;background:var(--accent);color:#fff;font-weight:600;font-size:14px;transition:background 150ms var(--ease)}
.login button:hover{background:var(--accent-deep)}

/* ---------- tabs ---------- */
.tabs{display:flex;gap:4px;margin-left:8px}
.tab{padding:6px 14px;border-radius:8px;font-size:13px;font-weight:500;color:var(--muted);transition:background 150ms var(--ease),color 150ms var(--ease)}
.tab:hover{background:var(--hover);color:var(--text)}
.tab.active{background:var(--accent-soft);color:var(--accent-deep)}
@media (prefers-color-scheme:dark){.tab.active{color:var(--accent)}}
@media (max-width:720px){.tab{padding:5px 11px}.tabs{margin-left:2px}}

/* ---------- text sharing ---------- */
.composer{padding:16px}
.composer textarea{width:100%;min-height:100px;resize:vertical;border:0;border-radius:12px;background:var(--bg2);color:var(--text);padding:12px 14px;font:inherit;font-size:13.5px;line-height:1.57;outline:0;transition:box-shadow 150ms var(--ease)}
.composer textarea:focus{box-shadow:0 0 0 2px var(--accent-soft)}
.composer-foot{display:flex;align-items:center;gap:10px;margin-top:12px}
.composer-foot .spacer{flex:1}
.snippet{padding:14px 16px;border-top:1px solid var(--line-soft)}
.snippet:first-child{border-top:0}
.snippet:hover{background:var(--hover)}
.s-head{display:flex;align-items:center;gap:10px;color:var(--muted);font-size:12px;margin-bottom:6px}
.s-head .spacer{flex:1}
.s-body{white-space:pre-wrap;word-break:break-word;font-size:13.5px;line-height:1.57;max-height:260px;overflow:auto}
/* 文本条目的操作（复制/下载/删除）常驻显示：复制是这里的主操作，不该藏在悬停里 */
.snippet .act{opacity:1}

/* ---------- restrained motion ---------- */
@keyframes ez-enter{from{opacity:0;transform:translateY(5px)}to{opacity:1;transform:none}}
tbody tr{animation:ez-enter 200ms var(--ease-em) both}
tbody tr:nth-child(2){animation-delay:.02s}
tbody tr:nth-child(3){animation-delay:.04s}
tbody tr:nth-child(4){animation-delay:.06s}
tbody tr:nth-child(n+5){animation-delay:.08s}
.snippet{animation:ez-enter 200ms var(--ease-em) both}
#modal.on .dialog{animation:ez-enter 200ms var(--ease-em) both}
@media (prefers-reduced-motion:reduce){
  *,*::before,*::after{animation-duration:.01ms!important;animation-iteration-count:1!important;transition-duration:.01ms!important}
}
"""#

    static let js = #"""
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
"""#
}
