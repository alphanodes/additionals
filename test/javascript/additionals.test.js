import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import { readFileSync } from 'fs';
import { resolve } from 'path';

// Load the script as text and execute in global scope to simulate traditional script loading
const scriptPath = resolve(__dirname, '../../assets/javascripts/additionals.js');
const scriptContent = readFileSync(scriptPath, 'utf-8');

// Mock Redmine Core globals
globalThis.replaceInHistory = vi.fn();
globalThis.ADDITIONALS_ICON_SPRITES = {
  core: '/assets/icons-abc123.svg',
  additionals: '/assets/plugin_assets/additionals/icons-def456.svg',
  additionals_custom: '/assets/plugin_assets/additionals/icons_custom-789abc.svg',
};

// Use indirect eval to execute in global scope (direct eval runs in module scope)
const globalEval = eval; // eslint-disable-line no-eval
globalEval(scriptContent);

describe('additionals.js', () => {
  // Redmine focuses the first text field of #content, unless something in there has the focus
  describe('focus on page load', () => {
    const place = (element, top) => {
      element.getClientRects = () => [{}];
      element.getBoundingClientRect = () => ({ top });
    };

    // the field is hidden without a position, as jsdom has no layout
    const loadPage = (html, fieldTop) => {
      document.body.innerHTML = `<div id="content">${html}</div>`;
      document.querySelectorAll('h2, .box').forEach(element => place(element, 0));
      const field = document.querySelector('.field');
      if (field && fieldTop !== undefined) { place(field, fieldTop); }
      window.dispatchEvent(new Event('DOMContentLoaded'));
    };

    const page = '<h2>Title</h2><textarea class="field"></textarea>';

    afterEach(() => {
      window.location.hash = '';
      document.body.innerHTML = '';
    });

    it('goes to the heading if the field is below the window', () => {
      const focus = vi.spyOn(HTMLElement.prototype, 'focus');
      loadPage(page, window.innerHeight + 100);

      expect(document.activeElement).toBe(document.querySelector('h2'));
      expect(focus).toHaveBeenCalledWith({ preventScroll: true });
      focus.mockRestore();
    });

    it('goes to the heading if the field is above the window of a restored page', () => {
      loadPage(page, -100);

      expect(document.activeElement).toBe(document.querySelector('h2'));
    });

    it('goes to the first shown element of a page without heading', () => {
      loadPage('<p>hidden</p><div class="box">Text</div><textarea class="field"></textarea>', window.innerHeight + 100);

      expect(document.activeElement).toBe(document.querySelector('.box'));
    });

    it('is left to Redmine if the field is in sight', () => {
      loadPage(page, window.innerHeight - 24);

      expect(document.activeElement).toBe(document.body);
    });

    it('is left to Redmine if the field is hidden', () => {
      loadPage(page);

      expect(document.activeElement).toBe(document.body);
    });

    it('goes to the field that asks for it', () => {
      loadPage(`<input type="search" class="box" autofocus>${page}`, window.innerHeight + 100);

      expect(document.activeElement).toBe(document.querySelector('.box'));
    });

    it('ignores a hidden field that asks for it', () => {
      loadPage(`<input type="search" autofocus>${page}`, window.innerHeight + 100);

      expect(document.activeElement).toBe(document.querySelector('h2'));
    });

    it('is left to Redmine if nothing above the field is shown', () => {
      loadPage('<div><textarea class="field"></textarea></div>', window.innerHeight + 100);

      expect(document.activeElement).toBe(document.body);
    });

    it('is left alone if the address names a part of the page', () => {
      window.location.hash = '#note-5';
      loadPage(page, window.innerHeight + 100);

      expect(document.activeElement).toBe(document.body);
    });

    it('stays with an element of the content that already has it', () => {
      document.body.innerHTML = `<div id="content">${page}<button>OK</button></div>`;
      place(document.querySelector('.field'), window.innerHeight + 100);
      document.querySelector('button').focus();
      window.dispatchEvent(new Event('DOMContentLoaded'));

      expect(document.activeElement).toBe(document.querySelector('button'));
    });
  });

  // Redmine blocks a posted form once it was submitted (data-submitted)
  describe('page restored with back', () => {
    const showPage = (persisted) => window.dispatchEvent(Object.assign(new Event('pageshow'), { persisted }));

    afterEach(() => { document.body.innerHTML = ''; });

    it('lets a form submitted before be sent again', () => {
      document.body.innerHTML = '<form method="post" data-submitted="true"></form>';
      showPage(true);

      expect(document.querySelector('form').hasAttribute('data-submitted')).toBe(false);
    });

    it('keeps a freshly loaded page from sending a form twice', () => {
      document.body.innerHTML = '<form method="post" data-submitted="true"></form>';
      showPage(false);

      expect(document.querySelector('form').hasAttribute('data-submitted')).toBe(true);
    });
  });

  it('defines no options of the date picker without Redmine 7.0', () => {
    expect('datepickerOptions' in window).toBe(false);
  });

  describe('openExternalUrlsInTab', () => {
    beforeEach(() => {
      document.body.innerHTML = `
        <a href="https://example.com" class="external">External</a>
        <a href="/internal" class="internal">Internal</a>
        <a href="https://other.com" class="external">Other</a>
      `;
    });

    it('sets target and rel on external links', () => {
      openExternalUrlsInTab();

      const externals = document.querySelectorAll('a.external');

      expect(externals[0].getAttribute('target')).toBe('_blank');
      expect(externals[0].getAttribute('rel')).toBe('noopener noreferrer');
      expect(externals[1].getAttribute('target')).toBe('_blank');
    });

    it('does not modify non-external links', () => {
      openExternalUrlsInTab();

      const internal = document.querySelector('a.internal');

      expect(internal.getAttribute('target')).toBeNull();
    });
  });

  describe('escapeHtml', () => {
    it('escapes markup and both quote types', () => {
      expect(escapeHtml('<a href="x" title=\'y\'>&</a>')).toBe('&lt;a href=&quot;x&quot; title=&#39;y&#39;&gt;&amp;&lt;/a&gt;');
    });

    it('returns an empty string for null', () => {
      expect(escapeHtml(null)).toBe('');
    });

    it('converts numbers to strings', () => {
      expect(escapeHtml(42)).toBe('42');
    });
  });

  describe('spriteIcon', () => {
    it('builds an icon from the core sprite by default', () => {
      const result = spriteIcon('email');

      expect(result).toContain('/assets/icons-abc123.svg#icon--email');
      expect(result).toContain('class="s18 icon-svg"');
      expect(result).toContain('aria-hidden="true"');
    });

    it('builds an icon from the additionals sprite', () => {
      const result = spriteIcon('heading', { sprite: 'additionals' });

      expect(result).toContain('/assets/plugin_assets/additionals/icons-def456.svg#icon--heading');
    });

    it('applies size and css class', () => {
      const result = spriteIcon('email', { size: 24, cssClass: 'symbol' });

      expect(result).toContain('class="s24 icon-svg symbol"');
    });

    it('renders a title element instead of aria-hidden', () => {
      const result = spriteIcon('email', { title: 'Send mail' });

      expect(result).toContain('<title>Send mail</title>');
      expect(result).not.toContain('aria-hidden');
    });

    it('escapes a title with markup', () => {
      const result = spriteIcon('email', { title: '<b>x</b>' });

      expect(result).toContain('&lt;b&gt;x&lt;/b&gt;');
    });

    it('strips characters that are not part of a sprite name', () => {
      const result = spriteIcon('email"><script>');

      expect(result).toContain('#icon--emailscript');
      expect(result).not.toContain('<script>');
    });

    it('returns an empty string for an unknown sprite', () => {
      expect(spriteIcon('email', { sprite: 'nope' })).toBe('');
    });

    it('returns an empty string for a blank name', () => {
      expect(spriteIcon('')).toBe('');
    });
  });

  describe('showPluginSettingsTab', () => {
    beforeEach(() => {
      document.body.innerHTML = `
        <form action="/settings/plugin/test">
          <div class="tabs">
            <a id="tab-general" class="selected" href="#">General</a>
            <a id="tab-advanced" href="#">Advanced</a>
          </div>
          <div id="tab-content-general" class="tab-content">General content</div>
          <div id="tab-content-advanced" class="tab-content" style="display:none">Advanced content</div>
        </form>
      `;
      globalThis.replaceInHistory.mockClear();
    });

    it('shows the selected tab content', () => {
      showPluginSettingsTab('advanced', '/settings/plugin/test?tab=advanced');

      expect(document.getElementById('tab-content-advanced').style.display).toBe('');
      expect(document.getElementById('tab-content-general').style.display).toBe('none');
    });

    it('updates the selected tab link', () => {
      showPluginSettingsTab('advanced', '/settings/plugin/test?tab=advanced');

      expect(document.getElementById('tab-advanced').classList.contains('selected')).toBe(true);
      expect(document.getElementById('tab-general').classList.contains('selected')).toBe(false);
    });

    it('calls replaceInHistory with url', () => {
      showPluginSettingsTab('advanced', '/settings/plugin/test?tab=advanced');

      expect(globalThis.replaceInHistory).toHaveBeenCalledWith('/settings/plugin/test?tab=advanced');
    });

    it('updates form action with tab parameter', () => {
      showPluginSettingsTab('advanced', '/settings/plugin/test?tab=advanced');

      expect(document.querySelector('form').getAttribute('action')).toContain('tab=advanced');
    });

    it('appends tab to URL without existing query params', () => {
      showPluginSettingsTab('general', '/url');

      expect(document.querySelector('form').getAttribute('action')).toBe('/settings/plugin/test?tab=general');
    });

    it('returns false', () => {
      const result = showPluginSettingsTab('advanced', '/url');

      expect(result).toBe(false);
    });
  });

  describe('variable cheat-sheets', () => {
    // markup as link_to_show_variables and the variable list render it
    function setupDom({ target = null, focusField = false } = {}) {
      const insertTarget = target ? ` data-insert-target="${target}"` : '';
      document.body.innerHTML = `
        <p>
          <input id="my_field" value="">
          <textarea id="other_field" class="variable-value"></textarea>
          <em class="info"><a href="#" class="show-variables">Show variables</a></em>
          <em class="info available-variables toggle-variables"${insertTarget}>
            <a href="#" class="var">{%name%}</a>
          </em>
        </p>
      `;

      if (focusField) {
        document.getElementById('other_field').dispatchEvent(new FocusEvent('focus'));
      }
    }

    function click(selector) {
      document.querySelector(selector)
        .dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true }));
    }

    it('reveals the list and hides the link', () => {
      setupDom();

      click('a.show-variables');

      expect(document.querySelector('em.available-variables').classList.contains('toggle-variables')).toBe(false);
      expect(document.querySelector('a.show-variables').style.display).toBe('none');
    });

    it('reveals the list named by data-show-target', () => {
      document.body.innerHTML = `
        <p>
          <em class="info"><a href="#" class="show-variables" data-show-target="second_list">Show</a></em>
          <em class="info available-variables toggle-variables" id="first_list"></em>
          <em class="info available-variables toggle-variables" id="second_list"></em>
        </p>
      `;

      click('a.show-variables');

      expect(document.getElementById('second_list').classList.contains('toggle-variables')).toBe(false);
      expect(document.getElementById('first_list').classList.contains('toggle-variables')).toBe(true);
    });

    it('inserts a variable into the field named by data-insert-target', () => {
      setupDom({ target: 'my_field' });

      click('a.var');

      expect(document.getElementById('my_field').value).toBe('{%name%}');
    });

    it('inserts a variable at the cursor position', () => {
      setupDom({ target: 'my_field' });
      const field = document.getElementById('my_field');
      field.value = 'ab';
      field.selectionStart = 1;
      field.selectionEnd = 1;

      click('a.var');

      expect(field.value).toBe('a{%name%}b');
    });

    it('inserts into the last focused field when no target is named', () => {
      setupDom({ focusField: true });

      click('a.var');

      expect(document.getElementById('other_field').value).toBe('{%name%}');
    });

    // A visual editor keeps the text somewhere else and the textarea hidden.
    // It learns about an insertion before and after, so it can put the caret of
    // the textarea where its own one is and show the result afterwards. With
    // nobody listening, the insertion stays exactly as it was.
    it('announces an insertion before and after it happens', () => {
      setupDom({ target: 'my_field' });
      const field = document.getElementById('my_field');
      const seen = [];
      field.addEventListener('additionals:before-insert-text', () => {
        seen.push(['before', field.value]);
        field.value = 'ab';
        field.setSelectionRange(1, 1);
      });
      field.addEventListener('additionals:text-inserted', () => { seen.push(['after', field.value]); });

      click('a.var');

      expect(seen).toEqual([['before', ''], ['after', 'a{%name%}b']]);
    });

    // The visual editor has the focus in a frame of its own, so it names the
    // field the variables are meant for itself.
    it('inserts into the field a visual editor names as focused', () => {
      setupDom();
      document.getElementById('other_field')
        .dispatchEvent(new CustomEvent('additionals:field-focus', { bubbles: true }));

      click('a.var');

      expect(document.getElementById('other_field').value).toBe('{%name%}');
    });

    it('leaves the fields alone when nothing was focused', () => {
      setupDom();

      click('a.var');

      expect(document.getElementById('my_field').value).toBe('');
      expect(document.getElementById('other_field').value).toBe('');
    });
  });

  describe('context menu with remote links', () => {
    beforeEach(() => {
      globalThis.contextMenuHide = vi.fn();
      document.body.innerHTML = `
        <div id="context-menu">
          <a href="/issue_tags/edit" data-remote="true" class="remote">Add</a>
          <a href="/issues/bulk_edit" class="plain">Edit</a>
        </div>
        <a href="/watchers/new" data-remote="true" class="outside">Add watcher</a>
      `;
    });

    afterEach(() => {
      delete globalThis.contextMenuHide;
    });

    // rails-ujs fires ajax:before on the link, bubbling, before it starts the request
    function ajaxBefore(selector) {
      document.querySelector(selector).dispatchEvent(new CustomEvent('ajax:before', { bubbles: true, cancelable: true }));
    }

    it('hides the menu only for its remote links', () => {
      [['#context-menu a.remote', 1], ['#context-menu a.plain', 0], ['a.outside', 0]].forEach(([selector, calls]) => {
        globalThis.contextMenuHide.mockClear();
        ajaxBefore(selector);

        expect(globalThis.contextMenuHide, selector).toHaveBeenCalledTimes(calls);
      });
    });

    it('does nothing without the context menu script of core', () => {
      delete globalThis.contextMenuHide;

      expect(() => ajaxBefore('#context-menu a.remote')).not.toThrow();
    });
  });
});
