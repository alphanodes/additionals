import { describe, it, expect, beforeEach, vi } from 'vitest';
import AdditionalsTilesSearchController from '../../../assets/javascripts/controllers/additionals_tiles_search_controller.js';

describe('AdditionalsTilesSearchController', () => {
  let controller;

  const tile = (name) => document.querySelector(`[data-name="${name}"]`);
  const group = (name) => document.querySelector(`[data-group="${name}"]`);

  const filter = (term) => {
    controller.inputTarget.value = term;
    controller.filter();
  };

  beforeEach(() => {
    document.body.innerHTML = `
      <div>
        <input type="search">
        <span class="hint" hidden>Enter opens: <strong></strong></span>
        <span class="none" hidden>No data to display</span>
        <section data-group="core">
          <a class="tile" data-name="users">
            <span class="tile-label" data-additionals-tiles-search-target="label">Users</span>
            <span class="tile-value">12</span><span class="tile-detail">10 active</span>
          </a>
          <a class="tile" data-name="groups"><span class="tile-label" data-additionals-tiles-search-target="label">Groups &lt;b&gt;</span></a>
        </section>
        <section data-group="system">
          <a class="tile" data-name="info" href="/admin/info#plugins"><span class="tile-label" data-additionals-tiles-search-target="label">Information</span></a>
        </section>
        <p class="nodata" hidden>No data to display</p>
      </div>`;

    controller = new AdditionalsTilesSearchController();
    controller.inputTarget = document.querySelector('input');
    controller.tileTargets = Array.from(document.querySelectorAll('.tile'));
    controller.groupTargets = Array.from(document.querySelectorAll('section'));
    controller.emptyTarget = document.querySelector('.nodata');
    controller.hintTarget = document.querySelector('.hint');
    controller.hitNameTarget = document.querySelector('.hint strong');
    controller.noneTarget = document.querySelector('.none');
    controller.hasNoneTarget = true;
    controller.filterTargets = [];
    controller.filteredTargets = [];
    controller.unfilteredTargets = [];
  });

  it('keeps the tiles matching the term, case insensitive', () => {
    filter('USER');

    expect([tile('users').hidden, tile('groups').hidden, tile('info').hidden]).toEqual([false, true, true]);
  });

  it('matches the label only, not the figures', () => {
    filter('active');

    expect(tile('users').hidden).toBe(true);
  });

  it('hides a group without a matching tile', () => {
    filter('user');

    expect([group('core').hidden, group('system').hidden]).toEqual([false, true]);
  });

  it('shows everything again for an empty term', () => {
    filter('user');
    filter('  ');

    expect(document.querySelectorAll('[hidden]').length).toBe(3);
    expect(controller.emptyTarget.hidden).toBe(true);
  });

  it('shows the empty note without any match', () => {
    filter('nothing');

    expect([group('core').hidden, group('system').hidden, controller.emptyTarget.hidden]).toEqual([true, true, false]);
    // announced by the live region of the search, hidden again with a match
    expect(controller.noneTarget.hidden).toBe(false);

    filter('info');

    expect(controller.noneTarget.hidden).toBe(true);
  });

  it('keeps the link of a tile without settings as it is', () => {
    filter('info');
    filter('');

    expect(tile('info').getAttribute('href')).toBe('/admin/info#plugins');
  });

  it('marks the matching part of the label as text', () => {
    filter('OUP');

    expect(tile('groups').querySelector('[data-additionals-tiles-search-target=label]').innerHTML).toBe('Gr<mark>oup</mark>s &lt;b&gt;');
  });

  it('removes the marks when the term changes', () => {
    filter('oup');
    filter('');

    expect(document.querySelectorAll('mark').length).toBe(0);
    expect(tile('groups').querySelector('[data-additionals-tiles-search-target=label]').textContent).toBe('Groups <b>');
  });

  it('frames the only match and names it in the hint', () => {
    filter('info');

    const shown = [tile('info').classList.contains('additionals-tiles-search-hit'), controller.hintTarget.hidden];

    expect([...shown, controller.hitNameTarget.textContent]).toEqual([true, false, 'Information']);
  });

  it('hides the hint with more than one match', () => {
    filter('info');
    filter('s');

    expect([document.querySelectorAll('.additionals-tiles-search-hit').length, controller.hintTarget.hidden]).toEqual([0, true]);
  });

  it('opens the only match on enter', () => {
    const click = vi.spyOn(tile('info'), 'click').mockImplementation(() => {});
    const event = new KeyboardEvent('keydown', { key: 'Enter', cancelable: true });
    filter('info');
    controller.open(event);

    expect([click.mock.calls.length, event.defaultPrevented]).toEqual([1, true]);
  });

  it('opens nothing on enter with more than one match', () => {
    const clicks = ['users', 'groups', 'info'].map((name) => vi.spyOn(tile(name), 'click').mockImplementation(() => {}));
    const event = new KeyboardEvent('keydown', { key: 'Enter', cancelable: true });
    filter('s');
    controller.open(event);

    expect([clicks.every((click) => click.mock.calls.length === 0), event.defaultPrevented]).toEqual([true, false]);
  });

  it('ignores enter while an input method composes', () => {
    const click = vi.spyOn(tile('info'), 'click').mockImplementation(() => {});
    filter('info');
    controller.open(new KeyboardEvent('keydown', { key: 'Enter', isComposing: true }));

    expect(click).not.toHaveBeenCalled();
  });

  it('compares in the language of the page, Turkish İ included', () => {
    document.documentElement.lang = 'tr';
    tile('groups').querySelector('[data-additionals-tiles-search-target=label]').textContent = 'İş tipleri';
    filter('tip');
    document.documentElement.lang = '';

    expect(tile('groups').querySelector('mark').textContent).toBe('tip');
  });

  describe('terms of a tile', () => {
    beforeEach(() => {
      tile('info').dataset.additionalsTilesSearchTerms = JSON.stringify(['Roadmap', 'Kanban']);
    });

    it('keeps a tile found by a term without showing the term', () => {
      filter('KANB');

      expect([tile('info').hidden, tile('users').hidden, group('core').hidden]).toEqual([false, true, true]);
      expect([tile('info').textContent, tile('info').getAttribute('href'), controller.hitNameTarget.textContent])
        .toEqual(['Information', '/admin/info#plugins', 'Information']);
    });

    it('matches terms from two characters on', () => {
      filter('k');

      expect(tile('info').hidden).toBe(true);
    });

    it('matches up to three characters at the start of a word only, more anywhere', () => {
      tile('info').dataset.additionalsTilesSearchTerms = JSON.stringify(['Wiki', 'Auslastung', 'Gesamtkapazität', 'Azure AI', '自动化规则']);
      const kept = ['ki', 'sla', 'ai', '规则', 'kapaz'].map((term) => {
        filter(term);
        return !tile('info').hidden;
      });

      expect(kept).toEqual([false, false, true, true, true]);
    });
  });

  it('shows a tile for the search only while a term of two characters finds it', () => {
    tile('info').dataset.additionalsTilesSearchOnly = 'true';
    const hidden = ['i', 'in', 'user', ''].map((term) => {
      filter(term);
      return tile('info').hidden;
    });

    expect(hidden).toEqual([true, false, true, true]);
    expect(tile('users').hidden).toBe(false);
  });

  describe('filter of the page', () => {
    beforeEach(() => {
      document.body.insertAdjacentHTML('beforeend', `
        <select id="topic"><option value="">all</option><option value="wiki" selected>Wiki</option></select>
        <select id="plugin"><option value="">all</option><option value="reporting">Reporting</option></select>
        <h2 class="filtered">Wiki</h2><h2 class="unfiltered" hidden>Extended settings</h2>`);
      controller.filterTargets = Array.from(document.querySelectorAll('select'));
      controller.filteredTargets = [document.querySelector('.filtered')];
      controller.unfilteredTargets = [document.querySelector('.unfiltered')];
      // left out by the filter
      tile('groups').dataset.additionalsTilesSearchOnly = 'true';
      tile('groups').hidden = true;
    });

    const state = () => [
      ...controller.filterTargets.map((select) => select.value),
      controller.filteredTargets[0].hidden,
      controller.unfilteredTargets[0].hidden,
      tile('groups').hidden,
    ];

    it('gives way to a search of two characters and is back without it', () => {
      filter('gr');
      expect(state()).toEqual(['', '', true, false, false]);

      filter('g');
      expect(state()).toEqual(['wiki', '', false, true, true]);

      filter('gro');
      filter('');
      expect(state()).toEqual(['wiki', '', false, true, true]);
    });
  });

  describe('settings of a tile', () => {
    const settings = [
      { key: 'company_name', label: 'Company name' },
      { key: 'company_info', label: 'Company information' },
      { key: 'pdf_orientation', label: 'Orientation' },
      { key: 'currency', label: 'Company currency' },
      { key: 'company_logo', label: 'Company logo' },
    ];

    const listed = (name) => Array.from(tile(name).querySelectorAll('.additionals-tiles-search-settings > span'))
      .map((line) => line.textContent);

    beforeEach(() => {
      const pdf = document.createElement('a');
      pdf.className = 'tile';
      pdf.dataset.name = 'pdf';
      pdf.setAttribute('href', '/admin/extended_settings/test_plugin/pdf');
      pdf.dataset.additionalsTilesSearchSettings = JSON.stringify(settings);
      pdf.innerHTML = '<span class="tile-label" data-additionals-tiles-search-target="label">PDF</span>';
      group('system').append(pdf);
      controller.tileTargets = Array.from(document.querySelectorAll('.tile'));
    });

    it('keeps a tile with a matching setting and leads it to the field', () => {
      filter('orient');

      expect([tile('pdf').hidden, listed('pdf'), tile('pdf').getAttribute('href')])
        .toEqual([false, ['Orientation'], '/admin/extended_settings/test_plugin/pdf#setting-pdf_orientation']);
      expect(tile('pdf').querySelector('.additionals-tiles-search-settings mark').textContent).toBe('Orient');
    });

    it('matches settings from two characters on', () => {
      filter('o');

      expect(tile('pdf').hidden).toBe(true);
    });

    it('lists no settings of a tile whose label matches', () => {
      filter('pdf');

      expect([listed('pdf'), tile('pdf').getAttribute('href')])
        .toEqual([[], '/admin/extended_settings/test_plugin/pdf']);
    });

    it('lists three settings and notes more', () => {
      filter('company');

      expect(listed('pdf')).toEqual(['Company name', 'Company information', 'Company currency', '…']);
    });

    it('is the tile as rendered again without a term', () => {
      filter('orient');
      filter('');

      expect([listed('pdf'), tile('pdf').getAttribute('href'), tile('pdf').hidden])
        .toEqual([[], '/admin/extended_settings/test_plugin/pdf', false]);
    });

    it('names the setting of the only match in the hint', () => {
      filter('orient');

      expect(controller.hitNameTarget.textContent).toBe('PDF » Orientation');
    });

    // A screen reader would announce a replaced text again on every key
    it('keeps the name of the hint while the match stays the same', () => {
      filter('orient');
      const name = controller.hitNameTarget.firstChild;
      filter('orienta');

      expect(controller.hitNameTarget.firstChild).toBe(name);
    });
  });
});
