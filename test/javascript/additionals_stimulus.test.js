import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { readFileSync } from 'fs';
import { resolve } from 'path';

// Load the script as text and execute in global scope to simulate traditional script loading
const scriptPath = resolve(__dirname, '../../assets/javascripts/additionals_stimulus.js');
const scriptContent = readFileSync(scriptPath, 'utf-8');

// Use indirect eval to execute in global scope (direct eval runs in module scope)
const globalEval = eval; // eslint-disable-line no-eval
globalEval(scriptContent);

describe('additionals_stimulus.js', () => {
  describe('colors', () => {
    it.each([
      ['#1971c2', [25, 113, 194]],
      ['#FFF', [255, 255, 255]],
      ['#f80', [255, 136, 0]],
      ['rgb(1, 20, 255)', [1, 20, 255]],
      ['red', null],
      ['#12345', null],
      ['', null],
      [undefined, null],
    ])('reads the parts of %s', (color, parts) => {
      expect(window.AdditionalsHelpers.colorParts(color)).toEqual(parts);
    });

    it.each([
      ['#000', 0],
      ['#fff', 1],
      ['#f00', 0.2126],
      ['#00ff00', 0.7152],
      ['rgb(0, 0, 255)', 0.0722],
      ['#808080', 0.2159],
      ['#0a0a0a', 0.003],
    ])('tells the luminance of %s', (color, luminance) => {
      expect(window.AdditionalsHelpers.colorLuminance(color)).toBeCloseTo(luminance, 4);
    });

    it('knows no luminance of other notations', () => {
      expect(window.AdditionalsHelpers.colorLuminance('red')).toBeNull();
    });
  });

  describe('loadLibrary', () => {
    const scripts = () => [...document.head.querySelectorAll('script[src^="/assets/"]')];
    // jsdom loads no scripts, the test fires their load and error events itself
    const finish = (event) => scripts().forEach((script) => script[`on${event}`]());
    // loadLibrary adds each asset after the previous one, asynchronously
    const tick = () => new Promise((done) => { setTimeout(done, 0); });

    // A page keeps loads for its lifetime, each test gets its own URLs
    let run = 0;
    const url = (file) => `/assets/${run}/${file}`;

    beforeEach(() => {
      run += 1;
      window.ADDITIONALS_LIBRARIES = {
        chartjs_treemap: [{ type: 'js', url: url('treemap.js') }],
        chartjs_matrix: [{ type: 'js', url: url('chart.js') }, { type: 'js', url: url('matrix.js') }],
        select_fields: [{ type: 'css', url: url('tom-select.css') }],
      };
    });

    afterEach(() => {
      document.head.querySelectorAll('script[src^="/assets/"], link[href^="/assets/"]').forEach((el) => el.remove());
      delete window.ADDITIONALS_LIBRARIES;
    });

    it('rejects an unknown library', async () => {
      await expect(window.AdditionalsHelpers.loadLibrary('unknown')).rejects.toThrow('Unknown library: unknown');
    });

    it('adds the script of a library to the page', async () => {
      window.AdditionalsHelpers.loadLibrary('chartjs_treemap');
      await tick();

      expect(scripts().map((script) => script.getAttribute('src'))).toEqual([url('treemap.js')]);
    });

    it('loads a stylesheet as link', async () => {
      window.AdditionalsHelpers.loadLibrary('select_fields');
      await tick();

      expect(document.head.querySelector(`link[rel="stylesheet"][href="${url('tom-select.css')}"]`)).not.toBeNull();
    });

    it('resolves once the library is loaded', async () => {
      const loaded = window.AdditionalsHelpers.loadLibrary('chartjs_treemap');
      await tick();
      finish('load');

      await expect(loaded).resolves.toBeUndefined();
    });

    // e.g. several maps on one page
    it('waits for an asset another caller is still loading', async () => {
      const loaded = vi.fn();
      window.AdditionalsHelpers.loadLibrary('chartjs_treemap');
      await tick();
      window.AdditionalsHelpers.loadLibrary('chartjs_treemap').then(loaded);
      await tick();

      expect(loaded).not.toHaveBeenCalled();

      finish('load');
      await tick();

      expect(loaded).toHaveBeenCalled();
    });

    // The assets of a library build on each other
    it('loads the next asset after the previous one', async () => {
      window.AdditionalsHelpers.loadLibrary('chartjs_matrix');
      await tick();
      const before = scripts().length;
      finish('load');
      await tick();

      expect([before, scripts().length]).toEqual([1, 2]);
    });

    it('adds a library requested twice only once', async () => {
      window.AdditionalsHelpers.loadLibrary('chartjs_treemap');
      window.AdditionalsHelpers.loadLibrary('chartjs_treemap');
      await tick();

      expect(scripts()).toHaveLength(1);
    });

    // e.g. from the libraries the server put into the head
    it('skips an asset the page has already', async () => {
      const script = document.createElement('script');
      script.setAttribute('src', url('treemap.js'));
      document.head.appendChild(script);

      await expect(window.AdditionalsHelpers.loadLibrary('chartjs_treemap')).resolves.toBeUndefined();
    });

    it('tries a failed library again on the next request', async () => {
      const failed = window.AdditionalsHelpers.loadLibrary('chartjs_treemap');
      await tick();
      finish('error');
      await expect(failed).rejects.toThrow(`Could not load ${url('treemap.js')}`);
      window.AdditionalsHelpers.loadLibrary('chartjs_treemap');
      await tick();

      expect(scripts()).toHaveLength(1);
    });
  });

  describe('clearWarnLeavingUnsaved', () => {
    let calls;

    beforeEach(() => {
      document.body.innerHTML = '<textarea id="a"></textarea><textarea id="b"></textarea>';
      calls = [];
      // jQuery is not available in jsdom; core's warnLeavingUnsaved keeps its flag in jQuery data
      vi.stubGlobal('$', vi.fn((selector) => {
        const elements = typeof selector === 'string' ? [...document.querySelectorAll(selector)] : [selector];
        return {
          toArray: () => elements,
          removeData: (key) => { calls.push(`removeData:${key}`); },
        };
      }));
    });

    afterEach(() => {
      vi.unstubAllGlobals();
    });

    it('drops the unsaved flag of all textareas by default', () => {
      window.AdditionalsHelpers.clearWarnLeavingUnsaved();

      expect($).toHaveBeenCalledWith('textarea');
    });

    it('passes the given textarea to jQuery', () => {
      const textarea = document.getElementById('a');

      window.AdditionalsHelpers.clearWarnLeavingUnsaved(textarea);

      expect($).toHaveBeenCalledWith(textarea);
    });

    it('removes the changed key from the jQuery data store', () => {
      window.AdditionalsHelpers.clearWarnLeavingUnsaved();

      expect(calls).toEqual(['removeData:changed']);
    });

    it('drops the flag only after a focused textarea fired its blur', () => {
      const textarea = document.getElementById('a');
      textarea.focus();
      textarea.addEventListener('blur', () => { calls.push('blur'); });

      window.AdditionalsHelpers.clearWarnLeavingUnsaved(textarea);

      expect(calls).toEqual(['blur', 'removeData:changed']);
    });

    it('keeps the focus on a focused textarea', () => {
      const textarea = document.getElementById('a');
      textarea.focus();

      window.AdditionalsHelpers.clearWarnLeavingUnsaved();

      expect(document.activeElement).toBe(textarea);
    });

    it('leaves the focus alone when no given textarea has it', () => {
      const other = document.getElementById('b');
      other.focus();
      other.addEventListener('blur', () => { calls.push('blur'); });

      window.AdditionalsHelpers.clearWarnLeavingUnsaved(document.getElementById('a'));

      expect(calls).toEqual(['removeData:changed']);
    });
  });

  // A label marked with data-cut-title, shortened after two lines by CSS
  describe('data-cut-title', () => {
    let label;

    beforeEach(() => {
      document.body.innerHTML = '<div><span data-cut-title style="overflow: hidden">Wiki pages (versions)</span></div>';
      label = document.querySelector('span');
    });

    afterEach(() => {
      document.body.innerHTML = '';
    });

    // jsdom has no layout: the text gets higher or wider than its room
    const room = (property, value) => Object.defineProperty(label, property, { value, configurable: true });
    const pointAt = () => label.dispatchEvent(new MouseEvent('mouseover', { bubbles: true }));

    it('gives a text shown in full no tooltip, it would only repeat it', () => {
      pointAt();

      expect(label.hasAttribute('title')).toBe(false);
    });

    it('names the whole text of a text shortened in height', () => {
      room('scrollHeight', 60);
      pointAt();

      expect(label.title).toBe('Wiki pages (versions)');
    });

    // A line height below the height of the font lets the letters stand out
    // of their lines by a pixel or two; a line cut off is a whole line
    it('gives a text standing out of its lines by a pixel no tooltip', () => {
      label.style.lineHeight = '20px';
      room('clientHeight', 40);
      room('scrollHeight', 41);
      pointAt();

      expect(label.hasAttribute('title')).toBe(false);
    });

    it('names the whole text of a text shortened by a line', () => {
      label.style.lineHeight = '20px';
      room('clientHeight', 40);
      room('scrollHeight', 61);
      pointAt();

      expect(label.title).toBe('Wiki pages (versions)');
    });

    it('names the whole text of a text cut in width', () => {
      room('scrollWidth', 300);
      pointAt();

      expect(label.title).toBe('Wiki pages (versions)');
    });

    // e.g. a link inside the text, reached with Tab
    it('names the whole text of a cut text reached with the keyboard', () => {
      room('scrollHeight', 60);
      label.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));

      expect(label.title).toBe('Wiki pages (versions)');
    });

    it('names nothing again when the pointer moves inside the text', () => {
      room('scrollWidth', 300);
      pointAt();
      label.removeAttribute('title');
      label.dispatchEvent(new MouseEvent('mouseover', { bubbles: true, relatedTarget: label }));

      expect(label.hasAttribute('title')).toBe(false);
    });

    // Firefox gives an inline link a scroll width but no client width, though
    // it hides nothing: only an element hiding its overflow cuts the text
    it('gives a text no tooltip for a link inside that hides nothing', () => {
      label.innerHTML = '<a href="/issues/3">Wiki pages (versions)</a>';
      Object.defineProperty(label.firstElementChild, 'scrollWidth', { value: 300 });
      pointAt();

      expect(label.hasAttribute('title')).toBe(false);
    });

    it('keeps a title of its own', () => {
      label.title = 'Explanation';
      room('scrollHeight', 60);
      pointAt();

      expect(label.title).toBe('Explanation');
    });

    // The room may grow (a wider column, a resized window) and the text may
    // change (edited in place) after the pointer came the first time
    it('takes its tooltip back once the text is shown in full', () => {
      room('scrollHeight', 60);
      pointAt();
      room('scrollHeight', 0);
      pointAt();

      expect(label.hasAttribute('title')).toBe(false);
    });

    it('names the changed text of a text still cut', () => {
      room('scrollHeight', 60);
      pointAt();
      label.textContent = 'Wiki pages (all versions)';
      pointAt();

      expect(label.title).toBe('Wiki pages (all versions)');
    });
  });
});
