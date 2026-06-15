(function () {
  "use strict";

  if (typeof location !== "undefined" && location.protocol === "file:") {
    document.body.innerHTML =
      '<div class="file-protocol-warn"><strong>Сторінку відкрито як файл.</strong><p>Так не працює: запити й WebSocket мають йти на сервер у мережі.</p><p>У додатку натисніть <strong>Сервер → Запустити сервер</strong>, потім відкрийте в браузері URL з кнопки <strong>Скопіювати адресу</strong> або з QR (формат <code>http://…:порт/</code>).</p></div>';
    return;
  }

  const LS = "kvshop_api_token";
  const LS_COLS = "kvshop_cols_v2";
  const LS_HIDDEN = "kvshop_web_hidden_cols";
  /** Як Main.qml — без «comment» у списку видимості. */
  const SCAN_COL_POPUP = ["time", "name", "tdb", "partno", "imei", "barcode", "fact", "qty", "zibrano", "diff"];
  const DB_COL_POPUP = ["name", "tdb", "partno", "imei", "barcode", "fact", "zibrano", "diff"];

  const userHidden = { scan: new Set(), db: new Set() };
  let diffFilter = { scan: /** @type {Set<string>|null} */ (null), db: null };
  let allRowsFromApi = [];
  let diffPopupWorking = [];
  let _popupOutsideHandler = null;
  let _mobileColWidthOutside = null;
  let mobileTablePinchScale = 1;
  let _copyCellTimer = 0;

  function closeMobileColWidthPopup() {
    const h = document.getElementById("mobileColWidthHost");
    if (h) h.hidden = true;
    const r = document.getElementById("mobileColWidthRange");
    if (r) r.oninput = null;
    if (_mobileColWidthOutside) {
      document.removeEventListener("pointerdown", _mobileColWidthOutside, true);
      _mobileColWidthOutside = null;
    }
    if (mobileBreakpointMq.matches && vColStorageKey && vKeys.length) {
      saveColWidths(vColStorageKey, colWidths.slice());
    }
  }

  function hideMobileKeyboardBubble() {
    const b = document.getElementById("mobileKeyboardBubble");
    if (b) b.hidden = true;
  }

  function showMobileKeyboardBubbleFor(el) {
    if (!mobileBreakpointMq.matches || !el) return;
    const b = document.getElementById("mobileKeyboardBubble");
    if (!b) return;
    if (el.getAttribute("inputmode") !== "none") {
      hideMobileKeyboardBubble();
      return;
    }
    const r = el.getBoundingClientRect();
    const bw = 54;
    const bh = 48;
    let left = r.left + r.width / 2 - bw / 2;
    let top = r.bottom + 8;
    left = Math.max(6, Math.min(left, window.innerWidth - bw - 6));
    top = Math.min(top, window.innerHeight - bh - 80);
    top = Math.max(6, top);
    b.style.left = left + "px";
    b.style.top = top + "px";
    window._kvKbBubbleTargetId = el.id;
    window._kvLastMobileInp = el.id;
    b.hidden = false;
  }

  function wireMobileKeyboardBubbleButton() {
    const b = document.getElementById("mobileKeyboardBubble");
    if (!b || b._kvBubbleWire) return;
    b._kvBubbleWire = true;
    b.addEventListener(
      "pointerdown",
      (e) => {
        e.preventDefault();
        e.stopPropagation();
        if (window._kvMobileInpBlurT) {
          clearTimeout(window._kvMobileInpBlurT);
          window._kvMobileInpBlurT = null;
        }
      },
      true,
    );
    b.addEventListener("click", (e) => {
      e.preventDefault();
      e.stopPropagation();
      if (window._kvMobileInpBlurT) {
        clearTimeout(window._kvMobileInpBlurT);
        window._kvMobileInpBlurT = null;
      }
      hideMobileKeyboardBubble();
      const id = window._kvKbBubbleTargetId || window._kvLastMobileInp || "barcodeInp";
      const el = document.getElementById(id === "searchInp" ? "searchInp" : "barcodeInp");
      if (!el || !mobileBreakpointMq.matches) return;
      el.removeAttribute("readonly");
      if (el.id === "searchInp") el.setAttribute("inputmode", "search");
      else el.setAttribute("inputmode", "text");
      el.focus();
      try {
        const n = el.value.length;
        el.setSelectionRange(n, n);
      } catch (err) {}
    });
  }

  function applyMobileTablePinchTransform() {
    const root = document.getElementById("virtGridRoot");
    if (!root) return;
    if (!mobileBreakpointMq.matches || (mobileTablePinchScale >= 0.999 && mobileTablePinchScale <= 1.001)) {
      root.style.zoom = "";
      root.style.transform = "";
      root.style.transformOrigin = "";
      root.style.width = "";
      return;
    }
    const s = mobileTablePinchScale;
    // zoom reflows layout (Chromium/Qt WebEngine): no empty “gutters” around scaled grid like with transform
    if (typeof CSS !== "undefined" && CSS.supports && CSS.supports("zoom", "1")) {
      root.style.zoom = String(s);
      root.style.transform = "";
      root.style.transformOrigin = "";
      root.style.width = "";
    } else {
      root.style.zoom = "";
      root.style.transform = "scale(" + s + ")";
      root.style.transformOrigin = "0 0";
      root.style.width = 100 / s + "%";
    }
  }

  function wireMobileTablePinch() {
    const host = document.getElementById("tableWrap");
    if (!host || host._kvPinchWire) return;
    host._kvPinchWire = true;
    let pinchDist0 = 0;
    let pinchScale0 = 1;
    function tdist(e) {
      const t0 = e.touches[0];
      const t1 = e.touches[1];
      const dx = t0.clientX - t1.clientX;
      const dy = t0.clientY - t1.clientY;
      return Math.sqrt(dx * dx + dy * dy);
    }
    host.addEventListener(
      "touchstart",
      (e) => {
        if (!mobileBreakpointMq.matches || e.touches.length !== 2) return;
        pinchDist0 = tdist(e);
        pinchScale0 = mobileTablePinchScale;
      },
      { passive: true },
    );
    host.addEventListener(
      "touchmove",
      (e) => {
        if (!mobileBreakpointMq.matches || e.touches.length !== 2 || pinchDist0 <= 0) return;
        e.preventDefault();
        const d = tdist(e);
        if (d <= 0) return;
        mobileTablePinchScale = Math.min(2.5, Math.max(0.25, pinchScale0 * (d / pinchDist0)));
        applyMobileTablePinchTransform();
      },
      { passive: false },
    );
    host.addEventListener(
      "touchend",
      (e) => {
        if (e.touches.length < 2) pinchDist0 = 0;
        if (!mobileBreakpointMq.matches) return;
        requestAnimationFrame(() => {
          syncVirtSpacerMinWidth();
          syncHeaderTransform();
        });
      },
      { passive: true },
    );
  }

  function safeInt(v) {
    const n = parseInt(String(v), 10);
    return Number.isFinite(n) ? n : 0;
  }

  function loadUserHiddenFromLs() {
    try {
      const o = JSON.parse(localStorage.getItem(LS_HIDDEN) || "{}");
      userHidden.scan = new Set(Array.isArray(o.scan) ? o.scan : []);
      userHidden.db = new Set(Array.isArray(o.db) ? o.db : []);
    } catch (e) {
      userHidden.scan = new Set();
      userHidden.db = new Set();
    }
  }

  function persistUserHidden() {
    try {
      localStorage.setItem(
        LS_HIDDEN,
        JSON.stringify({
          scan: [...userHidden.scan],
          db: [...userHidden.db],
        }),
      );
    } catch (e) {}
  }

  loadUserHiddenFromLs();

  const mobileBreakpointMq = window.matchMedia("(max-width: 768px)");

  let appConnected = false;
  try {
    localStorage.removeItem("kvshop_lan_host");
    localStorage.removeItem("kvshop_lan_port");
  } catch (e) {}
  let tab = "scan";
  let ws;
  let rowsCache = [];
  let searchMatches = [];
  let searchCursor = 0;
  let lastSearchQ = "";
  let syncPulseTimer = null;
  let lastWsMsgSelf = false;
  let wsReloadTimer = null;
  const V_ROW_H = 34;
  const V_BUFFER = 6;
  let vKeys = [];
  let vColStorageKey = "";
  let colWidths = [];
  let virtGen = 0;
  let lastVirtSlice = null;
  let tableInertiaRaf = null;
  let tableInertiaVX = 0;
  let tableInertiaVY = 0;
  /** Індекс видимого рядка у rowsCache; видалення на бекенді за row._apiIdx. */
  let webSelectedRow = -1;
  let rowCtxOutsideHandler = null;

  const DB_EDIT = new Set(["name", "tdb", "partno", "imei", "barcode", "fact", "comment"]);
  const SCAN_EDIT = new Set(["time", "qty", "name", "tdb", "partno", "imei", "barcode", "fact", "comment"]);

  /** Як у Main.qml / моделях Qt — порядок і підписи, без службових колонок у сітці */
  const SCAN_COLUMN_ORDER = ["time", "name", "tdb", "partno", "imei", "barcode", "fact", "qty", "zibrano", "diff", "comment"];
  const DB_COLUMN_ORDER = ["name", "tdb", "partno", "imei", "barcode", "fact", "zibrano", "diff", "comment"];
  const SCAN_HIDDEN = new Set(["scan_id", "icon", "id", "item_id"]);
  const DB_HIDDEN = new Set(["id"]);

  const COLUMN_LABEL_UK = {
    time: "Час",
    name: "Номенклатура",
    tdb: "ТДБ",
    partno: "Парт-номер",
    barcode: "Штрихкод",
    fact: "Факт",
    qty: "К-сть",
    zibrano: "Зібрано",
    diff: "Різниця",
    comment: "Коментар",
    imei: "Імей",
  };

  function columnLabel(key) {
    if (key === "fact") return tab === "db" ? "Факт 1С" : "Факт";
    return COLUMN_LABEL_UK[key] || key;
  }

  function visibleKeysForTab(sampleRow) {
    const order = tab === "db" ? DB_COLUMN_ORDER : SCAN_COLUMN_ORDER;
    const hide = tab === "db" ? DB_HIDDEN : SCAN_HIDDEN;
    const uhide = tab === "db" ? userHidden.db : userHidden.scan;
    const out = [];
    for (let oi = 0; oi < order.length; oi++) {
      const k = order[oi];
      if (hide.has(k)) continue;
      if (k !== "comment" && uhide.has(k)) continue;
      if (Object.prototype.hasOwnProperty.call(sampleRow, k)) out.push(k);
    }
    return out;
  }

  function applyDiffFilterRows(data) {
    const arr = Array.isArray(data) ? data : [];
    const f = tab === "db" ? diffFilter.db : diffFilter.scan;
    if (f === null) return arr.slice();
    return arr.filter((r) => f.has(String(r.diff ?? "0")));
  }

  function getAllUniqueDiffKeysFromData(arr) {
    const s = new Set();
    const a = Array.isArray(arr) ? arr : [];
    for (let i = 0; i < a.length; i++) s.add(String(a[i].diff ?? "0"));
    return s;
  }

  function getUniqueDiffValuesForPopup() {
    const cur = tab === "db" ? diffFilter.db : diffFilter.scan;
    const seen = new Set();
    const rows = [];
    const data = allRowsFromApi;
    for (let i = 0; i < data.length; i++) {
      const v = String(data[i].diff ?? "0");
      if (seen.has(v)) continue;
      seen.add(v);
      rows.push({
        key: v,
        label: v,
        checked: cur === null || cur.has(v),
      });
    }
    rows.sort((a, b) => safeInt(a.key) - safeInt(b.key));
    return rows;
  }

  function closeTablePopups() {
    if (_popupOutsideHandler) {
      document.removeEventListener("mousedown", _popupOutsideHandler, true);
      _popupOutsideHandler = null;
    }
    closeMobileColWidthPopup();
    const ch = document.getElementById("columnPopupHost");
    const dh = document.getElementById("diffPopupHost");
    if (ch) ch.hidden = true;
    if (dh) dh.hidden = true;
  }

  function armPopupOutsideClose() {
    if (_popupOutsideHandler) document.removeEventListener("mousedown", _popupOutsideHandler, true);
    _popupOutsideHandler = (ev) => {
      const cp = document.getElementById("columnPopupPanel");
      const dp = document.getElementById("diffPopupPanel");
      const cH = document.getElementById("columnPopupHost");
      const dH = document.getElementById("diffPopupHost");
      if ((cH && cH.hidden && dH && dH.hidden) || (!cH && !dH)) return;
      const inside = (cp && cp.contains(ev.target)) || (dp && dp.contains(ev.target));
      if (inside) return;
      closeTablePopups();
    };
    setTimeout(() => document.addEventListener("mousedown", _popupOutsideHandler, true), 0);
  }

  function applyRowSelectionVisual() {
    const host = document.getElementById("bodyRowsHost");
    if (!host) return;
    host.querySelectorAll(".data-row").forEach((tr) => {
      const ri = parseInt(tr.dataset.row, 10);
      tr.classList.toggle("sel", Number.isFinite(ri) && ri === webSelectedRow);
    });
  }

  function setWebRowSelection(ri) {
    webSelectedRow = ri;
    applyRowSelectionVisual();
  }

  function closeRowContextMenu() {
    const host = document.getElementById("rowContextHost");
    if (host) host.hidden = true;
    if (rowCtxOutsideHandler) {
      document.removeEventListener("mousedown", rowCtxOutsideHandler, true);
      rowCtxOutsideHandler = null;
    }
  }

  function armRowContextOutsideClose() {
    if (rowCtxOutsideHandler) document.removeEventListener("mousedown", rowCtxOutsideHandler, true);
    rowCtxOutsideHandler = (ev) => {
      const panel = document.getElementById("rowContextPanel");
      if (panel && panel.contains(ev.target)) return;
      closeRowContextMenu();
    };
    setTimeout(() => document.addEventListener("mousedown", rowCtxOutsideHandler, true), 0);
  }

  function openRowContextMenu(clientX, clientY) {
    closeTablePopups();
    const host = document.getElementById("rowContextHost");
    const panel = document.getElementById("rowContextPanel");
    if (!host || !panel) return;
    host.hidden = false;
    requestAnimationFrame(() => {
      positionPanel(panel, clientX, clientY);
      armRowContextOutsideClose();
    });
  }

  async function copyTextToClipboard(text) {
    const s = String(text ?? "");
    try {
      if (navigator.clipboard && navigator.clipboard.writeText) {
        await navigator.clipboard.writeText(s);
        return true;
      }
    } catch (_) {}
    try {
      const ta = document.createElement("textarea");
      ta.value = s;
      ta.setAttribute("readonly", "");
      ta.style.position = "fixed";
      ta.style.left = "-9999px";
      document.body.appendChild(ta);
      ta.select();
      const ok = document.execCommand("copy");
      document.body.removeChild(ta);
      return ok;
    } catch (_) {
      return false;
    }
  }

  function onTableWrapClick(e) {
    if (e.button !== 0) return;
    const cell = e.target.closest(".grid-cell");
    const tr = e.target.closest(".data-row");
    if (!cell || !tr) return;
    if (e.target.closest(".col-resize")) return;
    const ri = parseInt(tr.dataset.row, 10);
    if (!Number.isFinite(ri)) return;
    setWebRowSelection(ri);
    const text = cell.textContent ?? "";
    clearTimeout(_copyCellTimer);
    _copyCellTimer = setTimeout(() => {
      _copyCellTimer = 0;
      copyTextToClipboard(text).then((ok) => {
        if (ok) toast("Скопійовано", "sync");
      });
    }, 320);
  }

  function onTableWrapDblClick(e) {
    if (e.target.closest(".col-resize")) return;
    clearTimeout(_copyCellTimer);
    _copyCellTimer = 0;
  }

  function onTableWrapContextMenu(e) {
    const cell = e.target.closest(".grid-cell");
    const tr = e.target.closest(".data-row");
    if (!cell || !tr) return;
    e.preventDefault();
    const ri = parseInt(tr.dataset.row, 10);
    if (!Number.isFinite(ri)) return;
    setWebRowSelection(ri);
    openRowContextMenu(e.clientX, e.clientY);
  }

  function pendingDeleteIndices() {
    if (webSelectedRow < 0 || webSelectedRow >= rowsCache.length) return [];
    const row = rowsCache[webSelectedRow];
    if (!row || typeof row !== "object") return [];
    const idx = typeof row._apiIdx === "number" ? row._apiIdx : webSelectedRow;
    return [idx];
  }

  function openDeleteRowConfirm() {
    const modal = document.getElementById("deleteRowConfirm");
    const msg = document.getElementById("deleteRowMsg");
    if (!modal || !msg) return;
    closeRowContextMenu();
    if (tab === "db") {
      msg.textContent =
        "Товар буде повністю видалено з бази. Цю дію не скасувати — як підтвердження очищення у десктопі.";
    } else {
      msg.textContent =
        "Запис скану буде видалено; пов’язані з ним зміни кількості у базі теж відкотяться (логіка як у десктопі). Скасувати неможливо.";
    }
    modal.classList.add("open");
  }

  function closeDeleteRowConfirm() {
    const modal = document.getElementById("deleteRowConfirm");
    if (modal) modal.classList.remove("open");
  }

  async function execDeleteSelectedRow() {
    const indices = pendingDeleteIndices();
    if (!indices.length) {
      closeDeleteRowConfirm();
      return;
    }
    const path = tab === "db" ? "/api/db/delete-rows" : "/api/scans/delete-rows";
    const r = await api(path, {
      method: "POST",
      body: JSON.stringify({ indices }),
    });
    closeDeleteRowConfirm();
    if (!r.ok) {
      toast("Помилка видалення", "err");
      return;
    }
    toast("Видалено");
    webSelectedRow = -1;
    loadAll(false);
  }

  function positionPanel(panel, clientX, clientY) {
    if (!panel) return;
    panel.style.visibility = "hidden";
    panel.style.left = "0px";
    panel.style.top = "0px";
    const w = panel.offsetWidth;
    const h = panel.offsetHeight;
    const pad = 8;
    const left = Math.min(Math.max(pad, clientX), Math.max(pad, window.innerWidth - w - pad));
    const top = Math.min(Math.max(pad, clientY), Math.max(pad, window.innerHeight - h - pad));
    panel.style.left = left + "px";
    panel.style.top = top + "px";
    panel.style.visibility = "visible";
  }

  function openMobileColWidthPopup(colIdx, clientX, clientY) {
    if (!mobileBreakpointMq.matches || !vKeys.length) return;
    if (vKeys[colIdx] === "comment" && colIdx === vKeys.length - 1) return;
    hideMobileKeyboardBubble();
    closeTablePopups();
    const host = document.getElementById("mobileColWidthHost");
    const panel = document.getElementById("mobileColWidthPanel");
    const range = document.getElementById("mobileColWidthRange");
    const title = document.getElementById("mobileColWidthTitle");
    const valEl = document.getElementById("mobileColWidthVal");
    if (!host || !panel || !range || !title || !valEl) return;
    const k = vKeys[colIdx];
    title.textContent = columnLabel(k);
    const cur = colWidths[colIdx] != null ? colWidths[colIdx] : 120;
    const maxW = 1200;
    const wStep = 8;
    range.min = "48";
    range.max = String(maxW);
    range.step = String(wStep);
    const snap = (x) => Math.max(48, Math.min(maxW, Math.round(x / wStep) * wStep));
    range.value = String(snap(cur));
    const syncVal = () => {
      valEl.textContent = range.value + " px";
    };
    syncVal();
    range.oninput = () => {
      const w = snap(+range.value);
      range.value = String(w);
      colWidths[colIdx] = w;
      syncVal();
      applyColumnTemplate();
      syncHeaderTransform();
      requestAnimationFrame(() => {
        renderVirtualSlice(false);
      });
    };
    host.hidden = false;
    requestAnimationFrame(() => {
      positionPanel(panel, clientX, clientY);
      _mobileColWidthOutside = (ev) => {
        if (panel.contains(ev.target)) return;
        closeMobileColWidthPopup();
        requestAnimationFrame(() => {
          syncVirtSpacerMinWidth();
          renderVirtualSlice(true);
        });
      };
      setTimeout(() => document.addEventListener("pointerdown", _mobileColWidthOutside, true), 0);
    });
  }

  function refreshGridAfterColumnOrFilterChange() {
    const view = applyDiffFilterRows(allRowsFromApi);
    const vs = document.getElementById("virtScroll");
    const st = vs ? vs.scrollTop : 0;
    const sl = vs ? vs.scrollLeft : 0;
    if (!fastApplyRowsData(view)) renderTable(view);
    requestAnimationFrame(() => {
      const v2 = document.getElementById("virtScroll");
      if (v2) {
        v2.scrollTop = st;
        v2.scrollLeft = sl;
      }
      syncHeaderTransform();
      renderVirtualSlice(true);
    });
    if (lastSearchQ) runSearch(lastSearchQ, false, { noScroll: true });
  }

  function renderColumnPopupList() {
    const list = document.getElementById("columnPopupList");
    if (!list) return;
    list.innerHTML = "";
    const order = tab === "db" ? DB_COL_POPUP : SCAN_COL_POPUP;
    const u = tab === "db" ? userHidden.db : userHidden.scan;
    for (let i = 0; i < order.length; i++) {
      const k = order[i];
      const row = document.createElement("label");
      row.className = "popup-check-row";
      const cb = document.createElement("input");
      cb.type = "checkbox";
      cb.checked = !u.has(k);
      const span = document.createElement("span");
      span.textContent = columnLabel(k);
      row.appendChild(cb);
      row.appendChild(span);
      cb.onchange = () => {
        if (cb.checked) u.delete(k);
        else u.add(k);
        persistUserHidden();
        refreshGridAfterColumnOrFilterChange();
      };
      list.appendChild(row);
    }
  }

  function openColumnPopup(clientX, clientY) {
    if (!allRowsFromApi.length) return;
    closeTablePopups();
    renderColumnPopupList();
    const host = document.getElementById("columnPopupHost");
    const panel = document.getElementById("columnPopupPanel");
    if (!host || !panel) return;
    host.hidden = false;
    requestAnimationFrame(() => {
      positionPanel(panel, clientX, clientY);
      armPopupOutsideClose();
    });
  }

  function renderDiffPopupList() {
    const list = document.getElementById("diffPopupList");
    if (!list) return;
    list.innerHTML = "";
    for (let i = 0; i < diffPopupWorking.length; i++) {
      const ent = diffPopupWorking[i];
      const row = document.createElement("label");
      row.className = "popup-check-row";
      const cb = document.createElement("input");
      cb.type = "checkbox";
      cb.checked = !!ent.checked;
      const span = document.createElement("span");
      span.textContent = ent.label;
      row.appendChild(cb);
      row.appendChild(span);
      const idx = i;
      cb.onchange = () => {
        diffPopupWorking[idx] = { key: ent.key, label: ent.label, checked: cb.checked };
      };
      list.appendChild(row);
    }
  }

  function openDiffFilterPopup(clientX, clientY) {
    if (!allRowsFromApi.length) return;
    closeTablePopups();
    diffPopupWorking = getUniqueDiffValuesForPopup().map((x) => ({ key: x.key, label: x.label, checked: x.checked }));
    renderDiffPopupList();
    const host = document.getElementById("diffPopupHost");
    const panel = document.getElementById("diffPopupPanel");
    if (!host || !panel) return;
    host.hidden = false;
    requestAnimationFrame(() => {
      positionPanel(panel, clientX, clientY);
      armPopupOutsideClose();
    });
  }

  function applyDiffFilterFromWorking() {
    const allU = getAllUniqueDiffKeysFromData(allRowsFromApi);
    const keys = [];
    for (let i = 0; i < diffPopupWorking.length; i++) {
      if (diffPopupWorking[i].checked) keys.push(diffPopupWorking[i].key);
    }
    let next = null;
    if (keys.length === 0) next = new Set();
    else if (keys.length >= allU.size) next = null;
    else next = new Set(keys);
    if (tab === "db") diffFilter.db = next;
    else diffFilter.scan = next;
    closeTablePopups();
    refreshGridAfterColumnOrFilterChange();
  }

  function attachHeaderInteractions() {
    const row = document.getElementById("headerGridRow");
    if (!row) return;
    row.querySelectorAll(".header-plank-slot").forEach((slot, colIdx) => {
      const key = slot.getAttribute("data-col-key");
      const plank = slot.querySelector(".header-plank");
      if (!plank || !key) return;

      let lpTimer = null;
      let lpStartX = 0;
      let lpStartY = 0;
      plank.addEventListener(
        "pointerdown",
        (e) => {
          if (!mobileBreakpointMq.matches || key === "diff") return;
          if (e.target.closest(".col-resize")) return;
          lpStartX = e.clientX;
          lpStartY = e.clientY;
          lpTimer = window.setTimeout(() => {
            lpTimer = null;
            plank._kvSkipClick = true;
            const r = plank.getBoundingClientRect();
            openMobileColWidthPopup(colIdx, r.left + r.width * 0.5, r.bottom + 6);
          }, 480);
        },
        { passive: true },
      );
      plank.addEventListener(
        "contextmenu",
        (e) => {
          if (mobileBreakpointMq.matches) e.preventDefault();
        },
        true,
      );
      plank.addEventListener(
        "pointermove",
        (e) => {
          if (lpTimer == null) return;
          if (Math.abs(e.clientX - lpStartX) > 12 || Math.abs(e.clientY - lpStartY) > 12) {
            window.clearTimeout(lpTimer);
            lpTimer = null;
          }
        },
        { passive: true },
      );
      plank.addEventListener("pointerup", () => {
        if (lpTimer != null) {
          window.clearTimeout(lpTimer);
          lpTimer = null;
        }
      });
      plank.addEventListener("pointercancel", () => {
        if (lpTimer != null) {
          window.clearTimeout(lpTimer);
          lpTimer = null;
        }
      });

      plank.addEventListener(
        "click",
        (e) => {
          if (e.button !== 0) return;
          if (e.target.closest(".col-resize")) return;
          if (plank._kvSkipClick) {
            plank._kvSkipClick = false;
            e.preventDefault();
            e.stopPropagation();
            return;
          }
          if (mobileBreakpointMq.matches) {
            e.preventDefault();
            e.stopPropagation();
            plank._kvMbTapN = (plank._kvMbTapN || 0) + 1;
            if (plank._kvMbTapN === 1) {
              plank._kvMbTapTimer = window.setTimeout(() => {
                plank._kvMbTapTimer = null;
                plank._kvMbTapN = 0;
              }, 300);
            } else {
              window.clearTimeout(plank._kvMbTapTimer);
              plank._kvMbTapTimer = null;
              plank._kvMbTapN = 0;
              if (key === "diff") openDiffFilterPopup(e.clientX, e.clientY);
              else {
                const r = plank.getBoundingClientRect();
                openColumnPopup(r.left + r.width * 0.5, r.bottom + 4);
              }
            }
            return;
          }
          if (key === "diff") {
            e.preventDefault();
            e.stopPropagation();
            openDiffFilterPopup(e.clientX, e.clientY);
          }
        },
        true,
      );
      slot.addEventListener("contextmenu", (e) => {
        e.preventDefault();
        if (mobileBreakpointMq.matches) return;
        openColumnPopup(e.clientX, e.clientY);
      });
    });
  }

  function toast(msg, kind) {
    const el = document.getElementById("toast");
    if (!el) return;
    el.textContent = msg;
    el.classList.remove("err", "sync");
    if (kind === "err") el.classList.add("err");
    else if (kind === "sync") el.classList.add("sync");
    el.classList.add("show");
    clearTimeout(el._t);
    el._t = setTimeout(() => el.classList.remove("show"), kind === "sync" ? 1600 : 2400);
  }

  /** Той самий origin, з якого віддано сторінку (посилання з десктопу вже містить хост і порт). */
  function apiUrl(path) {
    const p = path.startsWith("/") ? path : "/" + path;
    return location.origin + p;
  }

  function wsUrl() {
    const wsProto = location.protocol === "https:" ? "wss:" : "ws:";
    return wsProto + "//" + location.host + "/ws";
  }

  function syncConnFieldsFromStorage() {
    const gpw = document.getElementById("gatePassword");
    const pwd = localStorage.getItem(LS) || "";
    if (gpw) gpw.value = pwd;
  }

  function getPassword() {
    const g = document.getElementById("gatePassword");
    const gv = g && String(g.value || "").trim();
    if (gv) return gv;
    return String(localStorage.getItem(LS) || "").trim();
  }

  let cellEditorState = null;

  function cancelCellEditor() {
    const host = document.getElementById("cellEditorHost");
    const inp = document.getElementById("cellEditorInput");
    if (!host || !inp) return;
    cellEditorState = null;
    host.hidden = true;
    host.setAttribute("aria-hidden", "true");
    document.removeEventListener("mousedown", cellEditorOutside, true);
    inp.value = "";
  }

  function cellEditorOutside(ev) {
    const host = document.getElementById("cellEditorHost");
    if (!host || host.hidden || !cellEditorState) return;
    if (host.contains(ev.target)) return;
    commitCellEditor();
  }

  function commitCellEditor() {
    const host = document.getElementById("cellEditorHost");
    const inp = document.getElementById("cellEditorInput");
    if (!host || !inp || !cellEditorState) return;
    const st = cellEditorState;
    const v = inp.value;
    cellEditorState = null;
    host.hidden = true;
    host.setAttribute("aria-hidden", "true");
    document.removeEventListener("mousedown", cellEditorOutside, true);
    inp.value = "";
    void applyCellValueChange(st, v);
  }

  function openCellEditor(td) {
    const host = document.getElementById("cellEditorHost");
    const inp = document.getElementById("cellEditorInput");
    if (!host || !inp) return;
    if (!host.hidden && cellEditorState) commitCellEditor();

    const tr = td.closest(".data-row");
    if (!tr) return;
    const ri = parseInt(tr.dataset.row, 10);
    const key = td.dataset.key;
    const row = rowsCache[ri];
    if (!row || key == null) return;

    const cur = String(row[key] ?? "");
    const r = td.getBoundingClientRect();
    host.style.left = Math.max(0, r.left) + "px";
    host.style.top = Math.max(0, r.top) + "px";
    host.style.width = Math.max(120, r.width) + "px";
    host.style.height = Math.max(28, r.height) + "px";

    cellEditorState = { ri, key, original: cur };
    inp.value = cur;
    host.hidden = false;
    host.setAttribute("aria-hidden", "false");
    setTimeout(() => {
      inp.focus();
      inp.select();
    }, 0);
    setTimeout(() => document.addEventListener("mousedown", cellEditorOutside, true), 0);
  }

  async function applyCellValueChange(st, v) {
    if (String(v) === String(st.original)) return;
    const row = rowsCache[st.ri];
    if (!row) return;
    const key = st.key;
    lastWsMsgSelf = true;
    if (tab === "db") {
      const id = row.id;
      if (id == null) {
        toast("Немає id рядка", "err");
        return;
      }
      const r = await api("/api/db/cell", {
        method: "PATCH",
        body: JSON.stringify({ item_id: id, field: key, value: v }),
      });
      if (!r.ok) {
        toast("Помилка збереження", "err");
        return;
      }
    } else {
      const scanId = row.scan_id;
      const itemId = row.item_id != null ? row.item_id : row.id;
      if (scanId == null || itemId == null) {
        toast("Немає scan_id / item_id", "err");
        return;
      }
      const r = await api("/api/scan/cell", {
        method: "PATCH",
        body: JSON.stringify({ scan_id: scanId, item_id: itemId, field: key, value: v }),
      });
      if (!r.ok) {
        toast("Помилка збереження", "err");
        return;
      }
    }
    toast("Збережено");
    loadAll(false);
  }

  function headers() {
    const t = getPassword();
    return { Authorization: "Bearer " + t };
  }

  function api(path, opts = {}) {
    const oh = opts.headers || {};
    const isJson = opts.body && typeof opts.body === "string" && (opts.method || "GET").toUpperCase() !== "GET";
    const hdr = { ...headers(), ...oh };
    if (isJson && !oh["Content-Type"]) hdr["Content-Type"] = "application/json";
    return fetch(apiUrl(path), { ...opts, headers: hdr });
  }

  function unlockApp() {
    appConnected = true;
    document.body.classList.remove("gate-locked");
    const gate = document.getElementById("connectGate");
    if (gate) gate.classList.remove("open");
    updateMobileSidebarFab();
    syncMode().catch(() => {});
    loadAll(false).catch(() => {});
    connectWs();
    const bc = document.getElementById("barcodeInp");
    if (mobileBreakpointMq.matches) {
      applyMobileInputReadonly();
      window._kvLastMobileInp = "barcodeInp";
    } else if (bc) setTimeout(() => bc.focus(), 100);
    setTimeout(() => {
      syncSidebarMirrorControls();
      updateMobileSidebarFab();
    }, 500);
  }

  function openConnectGate(errText) {
    appConnected = false;
    try {
      ws && ws.close();
    } catch (e) {}
    document.body.classList.add("gate-locked");
    openSidebar(false);
    const gate = document.getElementById("connectGate");
    if (gate) gate.classList.add("open");
    syncConnFieldsFromStorage();
    if (errText) toast(String(errText), "err");
  }

  async function submitConnection() {
    const gpw = document.getElementById("gatePassword");
    const pwd = ((gpw && gpw.value) || "").trim();
    if (!pwd) {
      toast("Введіть пароль.", "err");
      return;
    }
    localStorage.setItem(LS, pwd);
    syncConnFieldsFromStorage();
    let r;
    try {
      r = await fetch(apiUrl("/api/health"), { headers: { Authorization: "Bearer " + pwd } });
    } catch (e) {
      toast(
        "Немає зв’язку з цим адресом. Відкрийте сторінку з посилання або QR у десктопі (Сервер) і перевірте, що LAN-сервер запущений.",
        "err",
      );
      return;
    }
    if (r.status === 401 || r.status === 403) {
      toast("Невірний пароль. Має збігатися з десктопом. Після зміни пароля перезапустіть LAN-сервер.", "err");
      return;
    }
    if (r.status === 503) {
      toast("Сервер не приймає запити. Запустіть «Запустити сервер» у десктопі.", "err");
      return;
    }
    if (!r.ok) {
      toast("Помилка сервера (" + r.status + ").", "err");
      return;
    }
    unlockApp();
  }

  async function trySilentReconnect() {
    syncConnFieldsFromStorage();
    const pwd = (localStorage.getItem(LS) || "").trim();
    if (!pwd) {
      openConnectGate();
      return;
    }
    let r;
    try {
      r = await fetch(apiUrl("/api/health"), { headers: { Authorization: "Bearer " + pwd } });
    } catch (e) {
      openConnectGate();
      return;
    }
    if (r.ok) unlockApp();
    else openConnectGate();
  }

  function updateMobileSidebarFab() {}

  function setSearchStatus(text, err) {
    const el = document.getElementById("searchStatus");
    if (!el) return;
    el.textContent = text || "";
    el.classList.toggle("has-ok", !!text && !err);
    el.classList.toggle("has-err", !!err);
  }

  function syncSidebarMirrorControls() {
    const pairs = [
      ["tabScan", "tabScanMb"],
      ["tabDb", "tabDbMb"],
      ["btnBox", "btnBoxMb"],
      ["btnWh", "btnWhMb"],
    ];
    for (let i = 0; i < pairs.length; i++) {
      const mainId = pairs[i][0];
      const mbId = pairs[i][1];
      const a = document.getElementById(mainId);
      const b = document.getElementById(mbId);
      if (!a || !b) continue;
      b.className = a.className;
      const ap = a.getAttribute("aria-pressed");
      if (ap != null) b.setAttribute("aria-pressed", ap);
      else b.removeAttribute("aria-pressed");
    }
  }

  function applyMobileInputReadonly() {
    hideMobileKeyboardBubble();
    const b = document.getElementById("barcodeInp");
    const s = document.getElementById("searchInp");
    if (!mobileBreakpointMq.matches) {
      if (b) {
        b.removeAttribute("readonly");
        b.removeAttribute("inputmode");
      }
      if (s) {
        s.removeAttribute("readonly");
        s.removeAttribute("inputmode");
      }
      return;
    }
    if (b) {
      b.removeAttribute("readonly");
      b.setAttribute("inputmode", "none");
    }
    if (s) {
      s.removeAttribute("readonly");
      s.setAttribute("inputmode", "none");
    }
  }

  function wireMobileSidebarControls() {
    const sf = document.getElementById("mobileSidebarFab");
    if (sf && !sf._kvSfWire) {
      sf._kvSfWire = true;
      sf.addEventListener("click", () => {
        if (!mobileBreakpointMq.matches) return;
        openSidebar(true);
      });
    }

    wireMobileKeyboardBubbleButton();

    const b = document.getElementById("barcodeInp");
    const s = document.getElementById("searchInp");
    [b, s].forEach((el) => {
      if (!el || el._kvMblWire) return;
      el._kvMblWire = true;
      el.addEventListener(
        "pointerdown",
        () => {
          if (!mobileBreakpointMq.matches) return;
          window._kvLastMobileInp = el.id;
          if (el.getAttribute("inputmode") === "none")
            requestAnimationFrame(() => showMobileKeyboardBubbleFor(el));
        },
        { passive: true },
      );
      el.addEventListener(
        "focusin",
        () => {
          if (!mobileBreakpointMq.matches) return;
          if (el.getAttribute("inputmode") === "none")
            requestAnimationFrame(() => showMobileKeyboardBubbleFor(el));
        },
        true,
      );
      el.addEventListener("blur", () => {
        if (!mobileBreakpointMq.matches) return;
        if (window._kvMobileInpBlurT) clearTimeout(window._kvMobileInpBlurT);
        window._kvMobileInpBlurT = window.setTimeout(() => {
          window._kvMobileInpBlurT = null;
          const ae = document.activeElement;
          if (
            ae &&
            (ae.id === "barcodeInp" || ae.id === "searchInp") &&
            ae.getAttribute("inputmode") !== "none"
          ) {
            return;
          }
          applyMobileInputReadonly();
        }, 80);
      });
    });

    const dp = document.getElementById("dataPanel");
    if (dp && !dp._kvMblTapWire) {
      dp._kvMblTapWire = true;
      dp.addEventListener(
        "pointerdown",
        (e) => {
          if (!mobileBreakpointMq.matches) return;
          if (
            e.target.closest("#barcodeInp") ||
            e.target.closest("#searchInp") ||
            e.target.closest("#mobileKeyboardBubble") ||
            e.target.closest("#mobileSidebarFab") ||
            e.target.closest(".sidebar-panel") ||
            e.target.closest(".modal-back.open")
          )
            return;
          hideMobileKeyboardBubble();
          const ae = document.activeElement;
          if (ae && (ae.id === "barcodeInp" || ae.id === "searchInp")) ae.blur();
        },
        true,
      );
    }

    const rel = [
      ["tabScanMb", "tabScan"],
      ["tabDbMb", "tabDb"],
      ["btnBoxMb", "btnBox"],
      ["btnWhMb", "btnWh"],
    ];
    for (let i = 0; i < rel.length; i++) {
      const mb = document.getElementById(rel[i][0]);
      const main = document.getElementById(rel[i][1]);
      if (!mb || !main) continue;
      mb.onclick = () => main.click();
    }
  }

  function openSidebar(open) {
    const panel = document.getElementById("sidebarPanel");
    const scrim = document.getElementById("sidebarScrim");
    const menuBtn = document.getElementById("btnMenu");
    if (!panel || !scrim) return;
    if (open && mobileBreakpointMq.matches) {
      const ae = document.activeElement;
      if (ae && (ae.id === "barcodeInp" || ae.id === "searchInp")) {
        ae.blur();
      }
    }
    panel.classList.toggle("open", open);
    panel.setAttribute("aria-hidden", open ? "false" : "true");
    scrim.classList.toggle("open", open);
    scrim.setAttribute("aria-hidden", open ? "false" : "true");
    document.body.classList.toggle("sidebar-open", !!open);
    if (menuBtn) menuBtn.setAttribute("aria-expanded", open ? "true" : "false");
    hideMobileKeyboardBubble();
    updateMobileSidebarFab();
  }

  document.getElementById("btnMenu").onclick = () => openSidebar(true);
  document.getElementById("sidebarClose").onclick = () => openSidebar(false);
  document.getElementById("sidebarScrim").onclick = () => openSidebar(false);

  wireMobileSidebarControls();
  window._kvLastMobileInp = window._kvLastMobileInp || "barcodeInp";
  applyMobileInputReadonly();
  updateMobileSidebarFab();

  try {
    mobileBreakpointMq.addEventListener("change", () => {
      if (!mobileBreakpointMq.matches) {
        mobileTablePinchScale = 1;
        applyMobileTablePinchTransform();
      }
      applyMobileInputReadonly();
      updateMobileSidebarFab();
      syncSidebarMirrorControls();
      bindPanoramaScroll();
      if (!mobileBreakpointMq.matches && vColStorageKey) {
        attachColResize(vColStorageKey);
      }
      if (mobileBreakpointMq.matches && rowsCache.length && vKeys.length) {
        applyColumnTemplate();
        syncVirtSpacerMinWidth();
        syncHeaderTransform();
        renderVirtualSlice(true);
      }
    });
  } catch (e1) {
    try {
      mobileBreakpointMq.addListener(() => {
        if (!mobileBreakpointMq.matches) {
          mobileTablePinchScale = 1;
          applyMobileTablePinchTransform();
        }
        applyMobileInputReadonly();
        updateMobileSidebarFab();
        syncSidebarMirrorControls();
        bindPanoramaScroll();
        if (!mobileBreakpointMq.matches && vColStorageKey) {
          attachColResize(vColStorageKey);
        }
        if (mobileBreakpointMq.matches && rowsCache.length && vKeys.length) {
          applyColumnTemplate();
          syncVirtSpacerMinWidth();
          syncHeaderTransform();
          renderVirtualSlice(true);
        }
      });
    } catch (e2) {}
  }

  document.getElementById("btnGateConnect").onclick = () => {
    submitConnection();
  };

  document.getElementById("btnSidebarInvoice").onclick = () => {
    openSidebar(false);
    document.getElementById("invoiceSheet").classList.add("open");
  };
  document.getElementById("invoiceSheetClose").onclick = () => document.getElementById("invoiceSheet").classList.remove("open");

  document.getElementById("btnExportMenu").onclick = async () => {
    openSidebar(false);
    const r = await api("/api/export/xlsx");
    if (!r.ok) {
      toast("Експорт не вдався", "err");
      return;
    }
    const blob = await r.blob();
    const a = document.createElement("a");
    a.href = URL.createObjectURL(blob);
    a.download = "export.xlsx";
    a.click();
    toast("Файл завантажено");
  };
  document.getElementById("btnClearMenu").onclick = () => toast("Очищення доступне у десктопному додатку", "err");

  /** Як Main.qml + DialogInvoice: рядки штрихкодів та кількостей по вертикалі, порожньо в qty = 1 */
  function parseInvoicePasted(barcodes, quantities) {
    const bcLines = String(barcodes || "").split(/\r?\n/);
    const qLines = String(quantities || "").split(/\r?\n/);
    const lines = [];
    const n = Math.max(bcLines.length, qLines.length);
    for (let i = 0; i < n; i++) {
      const ident = (bcLines[i] || "").trim();
      if (!ident) continue;
      const qStr = (qLines[i] || "").trim();
      const q = qStr ? Math.max(1, Math.floor(parseFloat(qStr.replace(",", ".")) || 1)) : 1;
      lines.push({ code: ident, qty: q });
    }
    return lines;
  }

  document.getElementById("btnInvoiceLines").onclick = async () => {
    const lines = parseInvoicePasted(
      document.getElementById("invoiceBarcodes").value,
      document.getElementById("invoiceQty").value,
    );
    if (!lines.length) {
      toast("Немає рядків", "err");
      return;
    }
    const r = await api("/api/invoice/lines", { method: "POST", body: JSON.stringify({ lines }) });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) {
      toast(String(j.detail || "Помилка"), "err");
      return;
    }
    toast("Накладна: ок " + (j.ok || 0) + ", помилок " + (j.errors || 0));
    document.getElementById("invoiceBarcodes").value = "";
    document.getElementById("invoiceQty").value = "";
    loadAll(false);
  };

  document.getElementById("btnInvoiceUpload").onclick = async () => {
    const inp = document.getElementById("invoiceFile");
    if (!inp.files || !inp.files[0]) {
      toast("Оберіть файл", "err");
      return;
    }
    const fd = new FormData();
    fd.append("file", inp.files[0]);
    const t = getPassword();
    const r = await fetch(apiUrl("/api/invoice/upload"), {
      method: "POST",
      headers: { Authorization: "Bearer " + t },
      body: fd,
    });
    const j = await r.json().catch(() => ({}));
    const msg = document.getElementById("invoiceModalMsg");
    msg.textContent = (j.message || JSON.stringify(j)) + (j.ok ? "" : "");
    document.getElementById("invoiceModal").classList.add("open");
    if (j.ok) {
      inp.value = "";
      loadAll(false);
    }
  };
  document.getElementById("invoiceModalOk").onclick = () => {
    document.getElementById("invoiceModal").classList.remove("open");
  };

  function setTab(t) {
    tab = t;
    document.getElementById("tabScan").classList.toggle("active-tab", t === "scan");
    document.getElementById("tabDb").classList.toggle("active-tab", t === "db");
    searchMatches = [];
    searchCursor = 0;
    setSearchStatus("", false);
    closeRowContextMenu();
    webSelectedRow = -1;
    applyRowSelectionVisual();
    loadAll(false);
    syncSidebarMirrorControls();
  }
  document.getElementById("tabScan").onclick = () => setTab("scan");
  document.getElementById("tabDb").onclick = () => setTab("db");

  function escapeHtml(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  function layoutHeaderModeWatermarks(label) {
    const layer = document.getElementById("headerModeWatermark");
    if (!layer) return;
    layer.innerHTML = "";
    if (!label) {
      layer.hidden = true;
      layer.setAttribute("aria-hidden", "true");
      return;
    }
    let count = 6;
    let seed = 42;
    try {
      count = Math.max(1, Math.min(24, parseInt(localStorage.getItem("headerModeWatermarkCount") || "6", 10) || 6));
      seed = parseInt(localStorage.getItem("headerModeWatermarkSeed") || "42", 10) || 42;
    } catch (e) {}
    function pr(i, axis) {
      const s = seed + i * 97 + axis * 131;
      const x = Math.sin(s * 0.01) * 43758.5453;
      return x - Math.floor(x);
    }
    for (let i = 0; i < count; i++) {
      const span = document.createElement("span");
      span.className = "header-mode-wm-mark";
      span.textContent = label;
      span.style.left = 5 + pr(i, 0) * 72 + "%";
      span.style.top = 4 + pr(i, 1) * 78 + "%";
      layer.appendChild(span);
    }
    layer.hidden = false;
    layer.setAttribute("aria-hidden", "false");
  }

  function layoutTableModeWatermarks(label, modeClass) {
    const layer = document.getElementById("tableModeWatermarkLayer");
    if (!layer) return;
    layer.innerHTML = "";
    if (!label) {
      layer.hidden = true;
      layer.setAttribute("aria-hidden", "true");
      return;
    }
    let count = 6;
    let seed = 42;
    try {
      count = Math.max(1, Math.min(24, parseInt(localStorage.getItem("headerModeWatermarkCount") || "6", 10) || 6));
      seed = parseInt(localStorage.getItem("headerModeWatermarkSeed") || "42", 10) || 42;
    } catch (e) {}
    function pr(i, axis) {
      const s = seed + i * 149 + axis * 211;
      const x = Math.sin(s * 0.0077) * 43758.5453;
      return x - Math.floor(x);
    }
    const cls = modeClass === "wh" ? "table-mode-wm-mark table-mode-wm-mark--wh" : "table-mode-wm-mark table-mode-wm-mark--box";
    for (let i = 0; i < count; i++) {
      const span = document.createElement("span");
      span.className = cls;
      span.textContent = label;
      span.style.left = 4 + pr(i, 0) * 78 + "%";
      span.style.top = 3 + pr(i, 1) * 82 + "%";
      layer.appendChild(span);
    }
    layer.hidden = false;
    layer.setAttribute("aria-hidden", "false");
  }

  /** Зелений хедер + написи режиму у фоні панелі (під кнопками). */
  function syncHeaderModeUi() {
    const header = document.querySelector(".chrome-header-panel");
    const bx = document.getElementById("btnBox");
    const wh = document.getElementById("btnWh");
    let box = bx && bx.classList.contains("mode-on");
    let warehouse = wh && wh.classList.contains("mode-on");
    if (box && warehouse && wh) {
      wh.classList.remove("mode-on");
      wh.setAttribute("aria-pressed", "false");
      warehouse = false;
    }
    if (header) header.classList.toggle("mode-active", !!(box || warehouse));
    const label = box ? "Коробка" : warehouse ? "Склад" : null;
    layoutHeaderModeWatermarks(label);
    layoutTableModeWatermarks(label, warehouse ? "wh" : "box");
  }

  async function syncMode() {
    if (!appConnected) return;
    const r = await api("/api/mode");
    if (!r.ok) return;
    const j = await r.json();
    let box = !!j.box;
    let warehouse = !!j.warehouse;
    if (box && warehouse) warehouse = false;
    const bx = document.getElementById("btnBox");
    const wh = document.getElementById("btnWh");
    bx.classList.toggle("mode-on", box);
    wh.classList.toggle("mode-on", warehouse);
    bx.setAttribute("aria-pressed", box ? "true" : "false");
    wh.setAttribute("aria-pressed", warehouse ? "true" : "false");
    syncHeaderModeUi();
    syncSidebarMirrorControls();
  }

  async function putMode() {
    const box = document.getElementById("btnBox").classList.contains("mode-on");
    const wh = document.getElementById("btnWh").classList.contains("mode-on");
    await api("/api/mode", { method: "PUT", body: JSON.stringify({ box, warehouse: wh }) });
    syncHeaderModeUi();
    syncSidebarMirrorControls();
  }

  document.getElementById("btnBox").onclick = async () => {
    const bx = document.getElementById("btnBox");
    const wh = document.getElementById("btnWh");
    const wasOn = bx.classList.contains("mode-on");
    if (wasOn) {
      bx.classList.remove("mode-on");
    } else {
      bx.classList.add("mode-on");
      wh.classList.remove("mode-on");
    }
    bx.setAttribute("aria-pressed", bx.classList.contains("mode-on") ? "true" : "false");
    wh.setAttribute("aria-pressed", wh.classList.contains("mode-on") ? "true" : "false");
    await putMode();
  };
  document.getElementById("btnWh").onclick = async () => {
    const bx = document.getElementById("btnBox");
    const wh = document.getElementById("btnWh");
    const wasOn = wh.classList.contains("mode-on");
    if (wasOn) {
      wh.classList.remove("mode-on");
    } else {
      wh.classList.add("mode-on");
      bx.classList.remove("mode-on");
    }
    bx.setAttribute("aria-pressed", bx.classList.contains("mode-on") ? "true" : "false");
    wh.setAttribute("aria-pressed", wh.classList.contains("mode-on") ? "true" : "false");
    await putMode();
  };

  function findLocalSearchMatches(query) {
    const qf = String(query || "")
      .trim()
      .toLowerCase();
    if (!qf) return { matches: [], noResults: true };
    if (!rowsCache.length) return null;
    const matches = [];
    for (let i = 0; i < rowsCache.length; i++) {
      const row = rowsCache[i];
      let hit = false;
      for (const k of Object.keys(row)) {
        const cell = String(row[k] ?? "")
          .trim()
          .toLowerCase();
        if (cell.includes(qf)) {
          hit = true;
          break;
        }
      }
      if (hit) matches.push(i);
    }
    return { matches, noResults: matches.length === 0 };
  }

  function colStorageKey(keys) {
    return tab + "\t" + keys.join("\t");
  }

  function loadColWidths(key, n, keys) {
    try {
      const all = JSON.parse(localStorage.getItem(LS_COLS) || "{}");
      const w = all[key];
      if (Array.isArray(w) && w.length === n) return w;
    } catch (e) {}
    return Array.from({ length: n }, (_, i) => (keys[i] === "comment" ? 160 : 120));
  }

  function saveColWidths(key, widths) {
    try {
      const all = JSON.parse(localStorage.getItem(LS_COLS) || "{}");
      all[key] = widths;
      localStorage.setItem(LS_COLS, JSON.stringify(all));
    } catch (e) {}
  }

  function gridTemplateFromWidths() {
    return vKeys
      .map((k, i) => {
        const w = colWidths[i] != null ? colWidths[i] : k === "comment" ? 160 : 120;
        return Math.max(50, w) + "px";
      })
      .join(" ");
  }

  function applyColumnTemplate() {
    const root = document.getElementById("virtGridRoot");
    if (root) root.style.setProperty("--gtc", gridTemplateFromWidths());
  }

  function syncHeaderTransform() {
    const vs = document.getElementById("virtScroll");
    const ht = document.getElementById("headerTable");
    if (vs && ht) ht.style.transform = "translateX(" + -vs.scrollLeft + "px)";
  }

  function syncVirtSpacerMinWidth() {
    const ht = document.getElementById("headerTable");
    const sp = document.getElementById("virtSpacer");
    if (ht && sp) sp.style.minWidth = ht.scrollWidth + "px";
  }

  function attachColResize(storageKey) {
    if (mobileBreakpointMq.matches) return;
    const headerRow = document.getElementById("headerGridRow");
    if (!headerRow) return;
    headerRow.querySelectorAll(".col-resize").forEach((handle) => {
      handle.onmousedown = (e) => {
        e.preventDefault();
        e.stopPropagation();
        const i = +handle.dataset.col;
        const startX = e.clientX;
        const slots = headerRow.querySelectorAll(":scope > .header-plank-slot");
        const slot = slots[i];
        if (!slot) return;
        const startW = slot.getBoundingClientRect().width;
        function onMove(ev) {
          colWidths[i] = Math.max(50, startW + (ev.clientX - startX));
          applyColumnTemplate();
          syncHeaderTransform();
        }
        function onUp() {
          removeEventListener("mousemove", onMove);
          removeEventListener("mouseup", onUp);
          saveColWidths(storageKey, colWidths.slice());
          requestAnimationFrame(() => {
            syncVirtSpacerMinWidth();
            renderVirtualSlice(true);
          });
        }
        addEventListener("mousemove", onMove);
        addEventListener("mouseup", onUp);
      };
    });
  }

  function bindVirtScroll() {
    const vs = document.getElementById("virtScroll");
    if (!vs || vs._vbound) return;
    vs._vbound = true;
    let raf = null;
    const onScroll = () => {
      syncHeaderTransform();
      if (raf != null) return;
      raf = requestAnimationFrame(() => {
        raf = null;
        renderVirtualSlice(false);
      });
    };
    vs.addEventListener("scroll", onScroll, { passive: true });
    let roT = null;
    try {
      new ResizeObserver(() => {
        clearTimeout(roT);
        roT = setTimeout(() => renderVirtualSlice(true), 50);
      }).observe(vs);
    } catch (e) {}
    requestAnimationFrame(() => {
      syncHeaderTransform();
    });
  }

  function stopTableInertia() {
    if (tableInertiaRaf != null) {
      cancelAnimationFrame(tableInertiaRaf);
      tableInertiaRaf = null;
    }
    tableInertiaVX = 0;
    tableInertiaVY = 0;
    const vs0 = document.getElementById("virtScroll");
    if (vs0) {
      vs0.classList.remove("panorama-active");
      vs0.style.cursor = "";
    }
  }

  function tableInertiaStep() {
    const vs = document.getElementById("virtScroll");
    if (!vs) {
      stopTableInertia();
      return;
    }
    const friction = 0.92;
    const th = 0.48;
    let vx = tableInertiaVX;
    let vy = tableInertiaVY;

    if (Math.abs(vy) >= th) {
      const maxY = Math.max(0, vs.scrollHeight - vs.clientHeight);
      let ny = vs.scrollTop - vy;
      ny = Math.max(0, Math.min(maxY, ny));
      vs.scrollTop = ny;
      if (ny <= 0 || ny >= maxY) vy = 0;
      else vy *= friction;
    } else vy = 0;

    if (Math.abs(vx) >= th) {
      const maxX = Math.max(0, vs.scrollWidth - vs.clientWidth);
      let nx = vs.scrollLeft - vx;
      nx = Math.max(0, Math.min(maxX, nx));
      vs.scrollLeft = nx;
      syncHeaderTransform();
      if (nx <= 0 || nx >= maxX) vx = 0;
      else vx *= friction;
    } else vx = 0;

    tableInertiaVX = vx;
    tableInertiaVY = vy;
    renderVirtualSlice(false);

    if (Math.abs(vy) < th && Math.abs(vx) < th) {
      const maxY = Math.max(0, vs.scrollHeight - vs.clientHeight);
      vs.scrollTop = Math.round(Math.min(Math.max(0, vs.scrollTop), maxY) / V_ROW_H) * V_ROW_H;
      stopTableInertia();
      renderVirtualSlice(true);
      return;
    }
    tableInertiaRaf = requestAnimationFrame(tableInertiaStep);
  }

  function startTableInertia(vx, vy) {
    if (tableInertiaRaf != null) {
      cancelAnimationFrame(tableInertiaRaf);
      tableInertiaRaf = null;
    }
    tableInertiaVX = vx;
    tableInertiaVY = vy;
    tableInertiaRaf = requestAnimationFrame(tableInertiaStep);
  }

  /** Панорама + інерція лише на десктопі. На телефоні — нативний scroll (touch-action pan-x pan-y). */
  function bindPanoramaScroll() {
    const vs = document.getElementById("virtScroll");
    if (!vs) return;
    if (vs._panoAbort) {
      try {
        vs._panoAbort.abort();
      } catch (e) {}
    }
    vs._panoAbort = new AbortController();
    const ac = vs._panoAbort.signal;

    if (mobileBreakpointMq.matches) {
      stopTableInertia();
      vs.classList.remove("panorama-active");
      vs.style.cursor = "";
      vs.style.touchAction = "pan-x pan-y";
      return;
    }

    vs.style.touchAction = "none";
    const SLOP = 28;
    const RATIO = 2.85;
    const KICK = 2.65;
    const ITHR = 3.8;

    function setPanGrab(on) {
      if (on) {
        vs.classList.add("panorama-active");
        vs.style.cursor = "grabbing";
        try {
          getSelection().removeAllRanges();
        } catch (err) {}
      } else {
        vs.classList.remove("panorama-active");
        vs.style.cursor = "";
      }
    }

    if (!vs._panoramaSelectGuard) {
      vs._panoramaSelectGuard = true;
      const blockSel = (e) => {
        if (vs.classList.contains("panorama-active")) e.preventDefault();
      };
      vs.addEventListener("selectstart", blockSel, true);
      vs.addEventListener("dragstart", blockSel, true);
    }

    let st = null;
    const host = vs;
    function endPointer(e) {
      if (!st || e.pointerId !== st.pid) return;
      if (st.active) {
        if (st.mode === 2) {
          const ky = st.velY * KICK;
          if (Math.abs(ky) > ITHR) startTableInertia(0, ky);
        } else if (st.mode === 1) {
          const kx = st.velX * KICK;
          if (Math.abs(kx) > ITHR) startTableInertia(kx, 0);
        }
        setPanGrab(false);
      }
      if (st.cap) {
        try {
          host.releasePointerCapture(st.pid);
        } catch (err) {}
      }
      st = null;
    }
    host.addEventListener(
      "pointerdown",
      (e) => {
        if (e.button !== 0) return;
        if (e.target && e.target.closest && e.target.closest(".col-resize")) return;
        stopTableInertia();
        st = {
          startX: e.clientX,
          startY: e.clientY,
          lastX: e.clientX,
          lastY: e.clientY,
          mode: 0,
          active: false,
          pid: e.pointerId,
          cap: false,
          velX: 0,
          velY: 0,
        };
      },
      { signal: ac },
    );
    host.addEventListener(
      "pointermove",
      (e) => {
        if (!st || e.pointerId !== st.pid) return;
        if (!(e.buttons & 1)) return;
        const dx = e.clientX - st.lastX;
        const dy = e.clientY - st.lastY;
        st.lastX = e.clientX;
        st.lastY = e.clientY;
        const gadx = Math.abs(e.clientX - st.startX);
        const gady = Math.abs(e.clientY - st.startY);
        if (!st.active) {
          if (gadx < SLOP && gady < SLOP) return;
          st.active = true;
          let mode;
          if (gadx >= gady * RATIO) mode = 1;
          else if (gady >= gadx * RATIO) mode = 2;
          else mode = gadx >= gady ? 1 : 2;
          st.mode = mode;
          setPanGrab(true);
          try {
            host.setPointerCapture(e.pointerId);
            st.cap = true;
          } catch (err) {}
        }
        if (st.active) {
          try {
            getSelection().removeAllRanges();
          } catch (err) {}
        }
        if (st.mode === 1) {
          e.preventDefault();
          st.velX = st.velX * 0.76 + dx * 0.24;
          vs.scrollLeft -= dx;
          syncHeaderTransform();
          requestAnimationFrame(() => {
            renderVirtualSlice(false);
          });
        } else if (st.mode === 2) {
          e.preventDefault();
          st.velY = st.velY * 0.76 + dy * 0.24;
          vs.scrollTop -= dy;
          requestAnimationFrame(() => {
            renderVirtualSlice(false);
          });
        }
      },
      { passive: false, signal: ac },
    );
    host.addEventListener("pointerup", endPointer, { signal: ac });
    host.addEventListener("pointercancel", endPointer, { signal: ac });
    host.addEventListener("lostpointercapture", endPointer, { signal: ac });
  }

  function renderVirtualSlice(force) {
    const host = document.getElementById("bodyRowsHost");
    const scrollEl = document.getElementById("virtScroll");
    const spacer = document.getElementById("virtSpacer");
    const bodyLayer = document.getElementById("bodyTable");
    if (!host || !scrollEl || !spacer || !rowsCache.length || !vKeys.length) return;
    const n = rowsCache.length;
    const st = scrollEl.scrollTop;
    const vh = scrollEl.clientHeight || 400;
    const start = Math.max(0, Math.floor(st / V_ROW_H) - V_BUFFER);
    const end = Math.min(n, Math.max(start + 1, Math.ceil((st + vh) / V_ROW_H) + V_BUFFER));
    if (!force && lastVirtSlice && lastVirtSlice.g === virtGen && lastVirtSlice.a === start && lastVirtSlice.b === end) {
      applyHighlights();
      return;
    }
    lastVirtSlice = { g: virtGen, a: start, b: end };
    if (bodyLayer) {
      bodyLayer.style.transform = "translateY(" + start * V_ROW_H + "px)";
    }
    let h = "";
    for (let ri = start; ri < end; ri++) {
      const row = rowsCache[ri];
      const stripe = ri % 2 === 0 ? "tr-a" : "tr-b";
      h += '<div class="data-row ' + stripe + '" data-row="' + ri + '" role="row">';
      for (let ki = 0; ki < vKeys.length; ki++) {
        const k = vKeys[ki];
        const editable = (tab === "db" && DB_EDIT.has(k)) || (tab === "scan" && SCAN_EDIT.has(k));
        const cls = editable ? " grid-cell editable" : " grid-cell";
        h += '<div class="' + cls.trim() + '" role="gridcell" data-key="' + escapeHtml(k) + '">' + escapeHtml(String(row[k] ?? "")) + "</div>";
      }
      h += "</div>";
    }
    host.innerHTML = h;
    host.querySelectorAll(".grid-cell.editable").forEach((cell) => {
      cell.ondblclick = () => openCellEditor(cell);
    });
    applyHighlights();
    applyRowSelectionVisual();
  }

  function scrollToRow(i) {
    const scrollEl = document.getElementById("virtScroll");
    if (!scrollEl || !rowsCache.length) return;
    const idx = Math.max(0, Math.min(i, rowsCache.length - 1));
    const targetTop = idx * V_ROW_H;
    const vh = scrollEl.clientHeight;
    scrollEl.scrollTop = Math.max(0, targetTop - Math.max(0, (vh - V_ROW_H) / 2));
    syncHeaderTransform();
    renderVirtualSlice(true);
  }

  function applyHighlights() {
    const host = document.getElementById("bodyRowsHost");
    if (!host) return;
    host.querySelectorAll(".data-row").forEach((tr) => {
      tr.classList.remove("hi");
      const rowIdx = parseInt(tr.dataset.row, 10);
      if (searchMatches.length && rowIdx === searchMatches[searchCursor]) tr.classList.add("hi");
    });
  }

  function keysShallowEqual(a, b) {
    if (!a || !b || a.length !== b.length) return false;
    for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return false;
    return true;
  }

  function fastApplyRowsData(data) {
    if (!data || !data.length) return false;
    const nk = visibleKeysForTab(data[0]);
    if (!keysShallowEqual(vKeys, nk)) return false;
    const scrollEl = document.getElementById("virtScroll");
    const spacer = document.getElementById("virtSpacer");
    const host = document.getElementById("bodyRowsHost");
    if (!scrollEl || !spacer || !host) return false;
    const st = scrollEl.scrollTop;
    const sl = scrollEl.scrollLeft;
    rowsCache = data;
    if (webSelectedRow >= rowsCache.length) webSelectedRow = -1;
    virtGen++;
    lastVirtSlice = null;
    const totalH = data.length * V_ROW_H;
    spacer.style.height = totalH + "px";
    const maxTop = Math.max(0, totalH - scrollEl.clientHeight);
    scrollEl.scrollTop = Math.min(st, maxTop);
    scrollEl.scrollLeft = sl;
    requestAnimationFrame(() => {
      if (mobileBreakpointMq.matches && data.length) {
        applyColumnTemplate();
      }
      syncVirtSpacerMinWidth();
      syncHeaderTransform();
      renderVirtualSlice(true);
    });
    return true;
  }

  function renderTable(rows) {
    stopTableInertia();
    rowsCache = rows || [];
    if (webSelectedRow >= rowsCache.length) webSelectedRow = -1;
    const wrap = document.getElementById("tableWrap");
    vKeys = [];
    vColStorageKey = "";
    colWidths = [];
    lastVirtSlice = null;
    if (!rows || !rows.length) {
      mobileTablePinchScale = 1;
      applyMobileTablePinchTransform();
      if (!allRowsFromApi.length) {
        wrap.innerHTML = "<div class='empty-state'>Немає рядків</div>";
        webSelectedRow = -1;
        return;
      }
      rowsCache = [];
      virtGen++;
      vKeys = visibleKeysForTab(allRowsFromApi[0]);
      vColStorageKey = colStorageKey(vKeys);
      colWidths = loadColWidths(vColStorageKey, vKeys.length, vKeys);
      let headCellsE = "";
      vKeys.forEach((k, i) => {
        const noResize = false;
        headCellsE +=
          '<div class="header-plank-slot' +
          (noResize ? " no-resize" : "") +
          '" role="columnheader" data-col-key="' +
          escapeHtml(k) +
          '">' +
          '<div class="header-plank"><span class="th-txt">' +
          escapeHtml(columnLabel(k)) +
          "</span></div>" +
          (noResize ? "" : '<span class="col-resize" data-col="' + i + '"></span>') +
          "</div>";
      });
      wrap.innerHTML =
        '<div class="table-chrome-wrap" id="virtGridRoot" role="grid" aria-label="Дані">' +
        '<div class="table-header-clip">' +
        '<div class="grid-head-outer" id="headerTable">' +
        '<div class="header-plank-row" id="headerGridRow">' +
        headCellsE +
        "</div></div></div>" +
        '<div class="table-header-body-gap"></div>' +
        '<div class="table-body-panel">' +
        '<div class="virt-scroll" id="virtScroll">' +
        '<div class="virt-spacer" id="virtSpacer">' +
        '<div class="virt-body" id="bodyTable">' +
        '<div id="bodyRowsHost" role="rowgroup"></div></div></div></div></div></div>';
      const spacerE = document.getElementById("virtSpacer");
      if (spacerE) spacerE.style.height = "0px";
      const bodyLayerE = document.getElementById("bodyTable");
      if (bodyLayerE) bodyLayerE.style.transform = "translateY(0px)";
      applyColumnTemplate();
      bindVirtScroll();
      bindPanoramaScroll();
      attachColResize(vColStorageKey);
      attachHeaderInteractions();
      requestAnimationFrame(() => {
        wireMobileTablePinch();
        applyMobileTablePinchTransform();
        syncVirtSpacerMinWidth();
        syncHeaderTransform();
      });
      return;
    }
    virtGen++;
    vKeys = visibleKeysForTab(rows[0]);
    vColStorageKey = colStorageKey(vKeys);
    colWidths = loadColWidths(vColStorageKey, vKeys.length, vKeys);
    let headCells = "";
    vKeys.forEach((k, i) => {
      const noResize = false;
      headCells +=
        '<div class="header-plank-slot' +
        (noResize ? " no-resize" : "") +
        '" role="columnheader" data-col-key="' +
        escapeHtml(k) +
        '">' +
        '<div class="header-plank"><span class="th-txt">' +
        escapeHtml(columnLabel(k)) +
        "</span></div>" +
        (noResize ? "" : '<span class="col-resize" data-col="' + i + '"></span>') +
        "</div>";
    });
    wrap.innerHTML =
      '<div class="table-chrome-wrap" id="virtGridRoot" role="grid" aria-label="Дані">' +
      '<div class="table-header-clip">' +
      '<div class="grid-head-outer" id="headerTable">' +
      '<div class="header-plank-row" id="headerGridRow">' +
      headCells +
      "</div></div></div>" +
      '<div class="table-header-body-gap"></div>' +
      '<div class="table-body-panel">' +
      '<div class="virt-scroll" id="virtScroll">' +
      '<div class="virt-spacer" id="virtSpacer">' +
      '<div class="virt-body" id="bodyTable">' +
      '<div id="bodyRowsHost" role="rowgroup"></div></div></div></div></div></div>';
    const spacer = document.getElementById("virtSpacer");
    spacer.style.height = rows.length * V_ROW_H + "px";
    const bodyLayer = document.getElementById("bodyTable");
    if (bodyLayer) {
      bodyLayer.style.transform = "translateY(0px)";
    }
    applyColumnTemplate();
    bindVirtScroll();
    bindPanoramaScroll();
    attachColResize(vColStorageKey);
    attachHeaderInteractions();
    requestAnimationFrame(() => {
      wireMobileTablePinch();
      applyMobileTablePinchTransform();
      syncVirtSpacerMinWidth();
      syncHeaderTransform();
      renderVirtualSlice(true);
    });
  }

  function flashSyncFromNetwork() {
    const panel = document.getElementById("dataPanel");
    panel.classList.add("live-pulse", "sync-ripple");
    clearTimeout(syncPulseTimer);
    syncPulseTimer = setTimeout(() => {
      panel.classList.remove("live-pulse", "sync-ripple");
    }, 600);
  }

  function openConnErrorModal(reason) {
    const text =
      reason === "ws"
        ? "WebSocket: відмова в доступі або прострочена авторизація. Перевірте пароль і адресу у вікні підключення."
        : "HTTP 401/403: перевірте пароль (як у десктопу → Сервер) і що сторінку відкрито за посиланням або QR з програми.";
    openConnectGate(text);
  }

  document.getElementById("connModalOk").onclick = () => {
    document.getElementById("connModal").classList.remove("open");
    openConnectGate();
  };

  function setWsState(state, hintText) {
    document.body.dataset.ws = state;
    const wsHdr = document.getElementById("wsHeaderStatus");
    if (wsHdr) {
      wsHdr.textContent = "";
      wsHdr.classList.remove("has-warn", "has-err");
      if (state === "connecting") {
        wsHdr.textContent = "Підключення…";
        wsHdr.classList.add("has-warn");
      } else if (state === "offline") {
        wsHdr.textContent = hintText === "Немає пароля" ? "Немає пароля" : "Не в мережі";
        wsHdr.classList.add("has-err");
      } else if (state === "auth_error") {
        wsHdr.textContent = "Помилка доступу";
        wsHdr.classList.add("has-err");
      }
    }
    if (state === "auth_error" && hintText != null) toast(String(hintText), "err");
    syncHeaderModeUi();
  }

  async function loadAll(fromNetworkPulse) {
    if (!appConnected) return;
    clearTimeout(wsReloadTimer);
    wsReloadTimer = null;
    const path = tab === "db" ? "/api/items" : "/api/scans";
    const r = await api(path);
    if (!r.ok) {
      if (r.status === 401 || r.status === 403) {
        openConnErrorModal("http");
      }
      return;
    }
    const data = await r.json();
    allRowsFromApi = Array.isArray(data) ? data : [];
    for (let i = 0; i < allRowsFromApi.length; i++) {
      const row = allRowsFromApi[i];
      if (row && typeof row === "object") row._apiIdx = i;
    }
    const viewData = applyDiffFilterRows(allRowsFromApi);
    if (!fastApplyRowsData(viewData)) renderTable(viewData);
    if (lastSearchQ) runSearch(lastSearchQ, false, { noScroll: true });
    if (fromNetworkPulse) flashSyncFromNetwork();
  }

  async function doScan() {
    const barcode = document.getElementById("barcodeInp").value.trim();
    if (!barcode) {
      toast("Введіть штрихкод", "err");
      return;
    }
    const box = document.getElementById("btnBox").classList.contains("mode-on");
    const warehouse = document.getElementById("btnWh").classList.contains("mode-on");
    lastWsMsgSelf = true;
    const r = await api("/api/scan", {
      method: "POST",
      body: JSON.stringify({ barcode, box, warehouse }),
    });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) {
      toast(String(j.detail || "Помилка скану"), "err");
      return;
    }
    const bcEl = document.getElementById("barcodeInp");
    if (bcEl) bcEl.value = "";
    hideMobileKeyboardBubble();
    if (mobileBreakpointMq.matches) {
      if (bcEl) {
        bcEl.removeAttribute("readonly");
        bcEl.setAttribute("inputmode", "none");
        bcEl.focus();
        try {
          bcEl.setSelectionRange(0, 0);
        } catch (err) {}
        requestAnimationFrame(() => showMobileKeyboardBubbleFor(bcEl));
      }
    } else if (bcEl) {
      bcEl.focus();
      try {
        bcEl.setSelectionRange(0, 0);
      } catch (err2) {}
    }
    loadAll(false);
  }

  function isEnterNavigationKey(e) {
    return (
      e.key === "Enter" ||
      e.key === "NumpadEnter" ||
      e.key === "Go" ||
      e.code === "Enter" ||
      e.code === "NumpadEnter" ||
      e.keyCode === 13 ||
      e.which === 13
    );
  }

  const barcodeInpEl = document.getElementById("barcodeInp");
  let _kvBarcodeEnterAt = 0;
  function submitBarcodeOnEnter(e) {
    if (e.target !== barcodeInpEl) return;
    if (!isEnterNavigationKey(e)) return;
    const now = Date.now();
    if (now - _kvBarcodeEnterAt < 400) {
      e.preventDefault();
      return;
    }
    _kvBarcodeEnterAt = now;
    e.preventDefault();
    e.stopPropagation();
    void doScan();
  }

  barcodeInpEl.addEventListener("keydown", submitBarcodeOnEnter);
  barcodeInpEl.addEventListener("keyup", submitBarcodeOnEnter);

  async function runSearch(qRaw, advance, opts) {
    const noScroll = opts && opts.noScroll;
    const q = String(qRaw || "").trim();
    if (!q) {
      lastSearchQ = "";
      searchMatches = [];
      searchCursor = 0;
      setSearchStatus("", false);
      applyHighlights();
      return;
    }
    if (advance && q === lastSearchQ && searchMatches.length) {
      searchCursor = (searchCursor + 1) % searchMatches.length;
      setSearchStatus(searchMatches.length === 1 ? "1 збіг" : searchMatches.length + " збігів", false);
      scrollToRow(searchMatches[searchCursor]);
      return;
    }
    lastSearchQ = q;
    let j = findLocalSearchMatches(q);
    if (j === null) {
      const r = await api("/api/search?q=" + encodeURIComponent(q) + "&tab=" + tab);
      j = await r.json();
    }
    if (j.noResults || !(j.matches || []).length) {
      searchMatches = [];
      searchCursor = 0;
      if (mobileBreakpointMq.matches) {
        mobileTablePinchScale = 1;
        applyMobileTablePinchTransform();
      }
      setSearchStatus("Нічого не знайдено", true);
      applyHighlights();
      return;
    }
    const prevRow = searchMatches.length && searchCursor >= 0 ? searchMatches[searchCursor] : null;
    searchMatches = j.matches;
    if (noScroll && prevRow != null) {
      const ix = searchMatches.indexOf(prevRow);
      searchCursor = ix >= 0 ? ix : 0;
    } else {
      searchCursor = 0;
    }
    const n = searchMatches.length;
    setSearchStatus(n === 1 ? "1 збіг" : n + " збігів", false);
    if (!noScroll) scrollToRow(searchMatches[searchCursor]);
    else renderVirtualSlice(false);
  }

  const searchInpEl = document.getElementById("searchInp");
  searchInpEl.addEventListener("input", () => {
    if (!String(searchInpEl.value || "").trim()) {
      runSearch("", false);
    }
  });
  searchInpEl.addEventListener(
    "keydown",
    (e) => {
      if (!isEnterNavigationKey(e)) return;
      e.preventDefault();
      runSearch(searchInpEl.value, true);
    },
    true,
  );

  function connectWs() {
    if (!appConnected) return;
    const t = getPassword();
    if (!t) {
      setWsState("offline", "Немає пароля");
      return;
    }
    const url = wsUrl();
    try {
      ws && ws.close();
      setWsState("connecting", "Підключення…");
      ws = new WebSocket(url);
      ws.onopen = () => {
        try {
          ws.send(JSON.stringify({ type: "auth", token: t }));
        } catch (e) {
          setWsState("auth_error", "Помилка доступу");
          openConnErrorModal("ws");
        }
        setWsState("live", "Онлайн");
      };
      ws.onmessage = () => {
        const skipPulse = lastWsMsgSelf;
        lastWsMsgSelf = false;
        clearTimeout(wsReloadTimer);
        wsReloadTimer = setTimeout(() => {
          loadAll(!skipPulse);
        }, 320);
      };
      ws.onclose = (ev) => {
        if (ev.code === 4401) {
          setWsState("auth_error", "Помилка доступу");
          openConnErrorModal("ws");
        } else {
          setWsState("offline", "Оффлайн");
        }
      };
      ws.onerror = () => {
        setWsState("offline", "Оффлайн");
      };
    } catch (e) {
      setWsState("offline", "Оффлайн");
    }
  }

  try {
    const gpw = document.getElementById("gatePassword");
    if (gpw)
      gpw.addEventListener("keydown", (e) => {
        if (e.key === "Enter") {
          e.preventDefault();
          submitConnection();
        }
      });

    const colPD = document.getElementById("columnPopupDismiss");
    const colPO = document.getElementById("columnPopupConfirm");
    if (colPD) colPD.onclick = () => closeTablePopups();
    if (colPO) colPO.onclick = () => closeTablePopups();
    const mwOk = document.getElementById("mobileColWidthClose");
    if (mwOk)
      mwOk.onclick = () => {
        closeMobileColWidthPopup();
        requestAnimationFrame(() => {
          syncVirtSpacerMinWidth();
          renderVirtualSlice(true);
        });
      };

    const dAll = document.getElementById("diffSelectAll");
    const dNone = document.getElementById("diffSelectNone");
    if (dAll)
      dAll.onclick = () => {
        diffPopupWorking = diffPopupWorking.map((e) => ({ key: e.key, label: e.label, checked: true }));
        renderDiffPopupList();
      };
    if (dNone)
      dNone.onclick = () => {
        diffPopupWorking = diffPopupWorking.map((e) => ({ key: e.key, label: e.label, checked: false }));
        renderDiffPopupList();
      };
    const dCan = document.getElementById("diffPopupCancel");
    const dOk = document.getElementById("diffPopupOk");
    if (dCan) dCan.onclick = () => closeTablePopups();
    if (dOk) dOk.onclick = () => applyDiffFilterFromWorking();

    document.addEventListener("keydown", (e) => {
      if (e.key === "Escape") {
        if (cellEditorState) {
          e.preventDefault();
          cancelCellEditor();
          return;
        }
        closeRowContextMenu();
        closeDeleteRowConfirm();
        closeTablePopups();
        return;
      }
      if (e.key === "Delete") {
        if (!appConnected) return;
        const tag = (e.target && e.target.tagName) || "";
        if (tag === "INPUT" || tag === "TEXTAREA") return;
        if (webSelectedRow < 0) return;
        e.preventDefault();
        openDeleteRowConfirm();
      }
    });

    const tableWrapEl = document.getElementById("tableWrap");
    if (tableWrapEl && !tableWrapEl._rowSelectBound) {
      tableWrapEl._rowSelectBound = true;
      tableWrapEl.addEventListener("click", onTableWrapClick);
      tableWrapEl.addEventListener("dblclick", onTableWrapDblClick);
      tableWrapEl.addEventListener("contextmenu", onTableWrapContextMenu);
    }

    const delM = document.getElementById("deleteRowConfirm");
    const delCancel = document.getElementById("deleteRowCancel");
    const delOk = document.getElementById("deleteRowConfirmBtn");
    const rowDelBtn = document.getElementById("rowContextDelete");
    if (delCancel) delCancel.onclick = () => closeDeleteRowConfirm();
    if (delOk) delOk.onclick = () => execDeleteSelectedRow();
    if (delM) {
      delM.addEventListener("mousedown", (ev) => {
        if (ev.target === delM) closeDeleteRowConfirm();
      });
    }
    if (rowDelBtn) {
      rowDelBtn.onclick = () => {
        closeRowContextMenu();
        openDeleteRowConfirm();
      };
    }

    const celInp = document.getElementById("cellEditorInput");
    if (celInp) {
      celInp.addEventListener("keydown", (e) => {
        if (e.key === "Enter") {
          e.preventDefault();
          commitCellEditor();
        }
      });
    }

    trySilentReconnect();

    setInterval(function () {
      if (appConnected) loadAll(false).catch(function () {});
    }, 300000);

    document.addEventListener("visibilitychange", function () {
      if (!document.hidden && appConnected) loadAll(false).catch(function () {});
    });
  } catch (e) {
    var boot = document.createElement("div");
    boot.className = "file-protocol-warn";
    boot.innerHTML =
      "<strong>Помилка ініціалізації скрипта.</strong><p>Відкрийте консоль (F12) і надішліть текст помилки розробнику.</p><pre>" +
      String(e && e.message ? e.message : e) +
      "</pre>";
    document.body.appendChild(boot);
  }
})();
