/* exported AdditionalsHelpers */
// Foundation for Stimulus controllers: shared helpers (CSRF, fetch, colors,
// cut texts with their tooltip)

// A text shown in full gets no tooltip, it would only repeat it. A cut one
// gets its whole text, checked when the pointer comes as the room may change.
// Cut means hidden by the element or its first child: too wide; with lines,
// also shortened after some lines by CSS. Not by default: padding lets e.g. a
// chosen entry of a select field stand out a few pixels in height without
// hiding anything. Shortened means higher than its room by more than half a
// line: a line cut off is a whole one, while a line height below the height
// of the font lets the letters stand out of their lines by a pixel or two.
// Only an element hiding its overflow cuts: Firefox gives an inline link a
// scroll width but no client width, though it hides nothing. An open tooltip
// took the title until the pointer leaves. A title of its own stays; the one
// set here (data-cut-title-set) is judged again each time, as the room may
// have grown or the text changed since. Called when the pointer comes, before
// the tooltip looks for a title.
function titleCutText(element, { lines = false } = {}) {
  const set = 'cutTitleSet' in element.dataset;
  if ((element.title && !set) || element.hasAttribute('aria-describedby')) { return; }

  const text = element.firstElementChild || element;
  const overflows = (node) => {
    const style = getComputedStyle(node);
    // a line height of "normal" has no number, any surplus counts then
    const halfLine = (parseFloat(style.lineHeight) || 0) / 2;
    return (style.overflowX !== 'visible' && node.scrollWidth > node.clientWidth) ||
      (lines && style.overflowY !== 'visible' && node.scrollHeight - node.clientHeight > halfLine);
  };
  if ([element, text].some(overflows)) {
    element.title = text.textContent.trim();
    element.dataset.cutTitleSet = '';
  } else if (set) {
    element.removeAttribute('title');
    delete element.dataset.cutTitleSet;
  }
}

// Elements marked with data-cut-title, e.g. labels shortened after two lines,
// also those of blocks loaded after the page, reached with the pointer or the
// keyboard (a link inside). Captured at the window, so the title is there
// before any tooltip looks for it, also before additionals notes it in the
// capture at the document. A move inside the element is no coming: the
// waiting tooltip took the title already, which would come back as the
// tooltip of the browser.
function titleCutTextComing(event) {
  const element = event.target instanceof Element && event.target.closest('[data-cut-title]');
  if (element && !element.contains(event.relatedTarget)) { titleCutText(element, { lines: true }); }
}
window.addEventListener('mouseover', titleCutTextComing, true);
window.addEventListener('focusin', titleCutTextComing, true);

// Pending or finished loads of library assets, by URL
const additionalsAssetLoads = new Map();

// Loads one asset of a library unless the page has it already, e.g. from the
// libraries the server put into the head
function loadAdditionalsAsset({ type, url }) {
  // Asked first: the element of a running load is on the page already, its
  // library is not
  if (!additionalsAssetLoads.has(url)) {
    const selector = type === 'css' ? `link[href="${url}"]` : `script[src="${url}"]`;
    if (document.querySelector(selector)) {
      return Promise.resolve();
    }
    additionalsAssetLoads.set(url, new Promise((resolve, reject) => {
      const element = document.createElement(type === 'css' ? 'link' : 'script');
      if (type === 'css') {
        element.rel = 'stylesheet';
        element.href = url;
      } else {
        element.src = url;
      }
      element.onload = resolve;
      element.onerror = () => {
        additionalsAssetLoads.delete(url);
        element.remove();
        reject(new Error(`Could not load ${url}`));
      };
      document.head.appendChild(element);
    }));
  }
  return additionalsAssetLoads.get(url);
}

// Red, green and blue of #rgb, #rrggbb and rgb(), null for other notations
function colorParts(color) {
  const rgb = /^rgb\((\d+),\s*(\d+),\s*(\d+)\)$/.exec(color || '');
  if (rgb) {
    return rgb.slice(1).map(Number);
  }
  const hex = /^#([0-9a-f]{3}|[0-9a-f]{6})$/i.exec(color || '');
  if (!hex) {
    return null;
  }
  const digits = hex[1].length === 3 ? hex[1].replace(/./g, '$&$&') : hex[1];
  return digits.match(/../g).map((part) => parseInt(part, 16));
}

// Relative luminance of a color as WCAG defines it, null for notations
// colorParts does not read
function colorLuminance(color) {
  const parts = colorParts(color);
  if (!parts) {
    return null;
  }
  const [red, green, blue] = parts.map((part) => part / 255)
    .map((part) => (part <= 0.04045 ? part / 12.92 : ((part + 0.055) / 1.055) ** 2.4));
  return (0.2126 * red) + (0.7152 * green) + (0.0722 * blue);
}

window.AdditionalsHelpers = {
  titleCutText,
  colorParts,
  colorLuminance,

  csrfToken() {
    const meta = document.querySelector('meta[name="csrf-token"]');
    return meta && meta.content;
  },

  async fetchJSON(url, options = {}) {
    const { headers, ...rest } = options;
    const merged = {
      'X-CSRF-Token': this.csrfToken(),
      Accept: 'application/json',
      ...headers,
    };
    // Remove undefined values (e.g., Content-Type: undefined for FormData)
    Object.keys(merged).forEach((key) => {
      if (merged[key] === undefined) { delete merged[key]; }
    });
    const response = await fetch(url, { ...rest, headers: merged });

    if (!response.ok) {
      const err = await response.json().catch(() => ({ error: response.statusText }));
      throw new Error(err.error || response.statusText);
    }

    return response.json();
  },

  // Loads a library of Additionals::LibraryRegistry on demand, once per page,
  // e.g. for a block that needs it with certain settings only. The assets of
  // a library build on each other and load in order.
  loadLibrary(name) {
    const assets = (window.ADDITIONALS_LIBRARIES || {})[name];
    if (!assets) {
      return Promise.reject(new Error(`Unknown library: ${name}`));
    }
    return assets.reduce((loaded, asset) => loaded.then(() => loadAdditionalsAsset(asset)), Promise.resolve());
  },

  // Drops the unsaved flag of Redmine core's warnLeavingUnsaved after an async submit, which
  // the core submit listener does not see. Core keeps the flag in jQuery's internal data
  // store, so deleting a data-changed attribute (dataset) has no effect.
  // A focused textarea is blurred first: its pending change event, which core's leave check
  // triggers with blur() as well, would set the flag again. Focusing it again resets the
  // value the browser compares against.
  clearWarnLeavingUnsaved(textareas = 'textarea') {
    const $textareas = $(textareas);
    const focused = $textareas.toArray().includes(document.activeElement) ? document.activeElement : null;

    if (focused) { focused.blur(); }
    $textareas.removeData('changed');
    if (focused) { focused.focus(); }
  },
};
