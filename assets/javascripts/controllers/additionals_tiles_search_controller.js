import { Controller } from '@hotwired/stimulus';

// Filters tiles by their label while typing (not by figures or other text of
// a tile), marks the matching part, hides groups without a match and notes
// when nothing matches. With a single match left, Enter opens it. Used by the
// page of extended settings, open to other pages with tiles.
//
// A tile can name its settings (data-additionals-tiles-search-settings, JSON
// of { key, label }): from two characters on a matching setting keeps its
// tile, lists the setting on it and lets the tile lead to the field.
class AdditionalsTilesSearchController extends Controller {
  static targets = ['input', 'tile', 'label', 'group', 'empty', 'hint', 'hitName', 'none'];

  // Matching settings listed on a tile, more are noted with an ellipsis
  static MAX_SETTINGS = 3;

  // A single character matches settings of nearly every tile
  static MIN_SETTINGS_TERM = 2;

  filter() {
    const term = AdditionalsTilesSearchController.lower(this.inputTarget.value.trim());
    this.tileTargets.forEach((tile) => {
      const label = AdditionalsTilesSearchController.label(tile);
      const at = term === '' ? -1 : AdditionalsTilesSearchController.lower(label.textContent).indexOf(term);
      const settings = at === -1 ? AdditionalsTilesSearchController.matchingSettings(tile, term) : [];
      tile.hidden = term !== '' && at === -1 && settings.length === 0;
      AdditionalsTilesSearchController.mark(label, at, term.length);
      AdditionalsTilesSearchController.showSettings(tile, settings, term);
    });
    this.groupTargets.forEach((group) => {
      group.hidden = !this.tileTargets.some((tile) => !tile.hidden && group.contains(tile));
    });
    this.emptyTarget.hidden = this.tileTargets.some((tile) => !tile.hidden);
    if (this.hasNoneTarget) {
      this.noneTarget.hidden = this.emptyTarget.hidden;
    }
    this.showHit();
  }

  open(event) {
    // Enter that confirms the input of an IME (Japanese, Chinese, Korean),
    // Safari reports it after compositionend with keyCode 229
    if (event.isComposing || event.keyCode === 229) {
      return;
    }

    const hit = this.hit();
    if (hit) {
      event.preventDefault();
      hit.click();
    }
  }

  // The only tile left by a search term, null without a term or with more
  hit() {
    if (this.inputTarget.value.trim() === '') {
      return null;
    }

    const visible = this.tileTargets.filter((tile) => !tile.hidden);
    return visible.length === 1 ? visible[0] : null;
  }

  // Frames the only tile left and names it in the hint that Enter opens it,
  // with the setting it leads to
  showHit() {
    const hit = this.hit();
    this.tileTargets.forEach((tile) => tile.classList.toggle('additionals-tiles-search-hit', tile === hit));
    this.hintTarget.hidden = !hit;
    // Unchanged text stays: a screen reader would announce it again
    const name = hit ? AdditionalsTilesSearchController.hitName(hit) : '';
    if (this.hitNameTarget.textContent !== name) {
      this.hitNameTarget.textContent = name;
    }
  }

  static hitName(tile) {
    const name = AdditionalsTilesSearchController.label(tile).textContent;
    const setting = tile.querySelector('.additionals-tiles-search-settings > span');
    return setting ? `${name} » ${setting.textContent}` : name;
  }

  // Lower case in the language of the page: toLowerCase turns the Turkish
  // İ into two characters, the position of a match would not fit the label
  static lower(text) {
    return text.toLocaleLowerCase(document.documentElement.lang || undefined);
  }

  static label(tile) {
    return tile.querySelector('[data-additionals-tiles-search-target~="label"]');
  }

  // The settings of a tile whose name contains the term, with its position
  static matchingSettings(tile, term) {
    if (term.length < AdditionalsTilesSearchController.MIN_SETTINGS_TERM) {
      return [];
    }

    return AdditionalsTilesSearchController.settings(tile)
      .map((setting) => ({ ...setting, at: AdditionalsTilesSearchController.lower(setting.label).indexOf(term) }))
      .filter((setting) => setting.at !== -1);
  }

  static settings(tile) {
    const json = tile.dataset.additionalsTilesSearchSettings;
    return json ? JSON.parse(json) : [];
  }

  // Lists the matching settings below the label and leads the tile to the
  // first of them; without any the tile is as rendered again. A tile without
  // settings keeps its link as it is (with an anchor of its own).
  static showSettings(tile, settings, term) {
    tile.querySelector('.additionals-tiles-search-settings')?.remove();
    const href = tile.getAttribute('href');
    if (href && tile.dataset.additionalsTilesSearchSettings) {
      const base = href.split('#')[0];
      tile.setAttribute('href', settings.length ? `${base}#setting-${settings[0].key}` : base);
    }
    if (settings.length === 0) {
      return;
    }

    const list = document.createElement('span');
    list.className = 'additionals-tiles-search-settings';
    settings.slice(0, AdditionalsTilesSearchController.MAX_SETTINGS).forEach((setting) => {
      const line = document.createElement('span');
      line.textContent = setting.label;
      AdditionalsTilesSearchController.mark(line, setting.at, term.length);
      list.append(line);
    });
    if (settings.length > AdditionalsTilesSearchController.MAX_SETTINGS) {
      list.append(Object.assign(document.createElement('span'), { textContent: '…' }));
    }
    tile.append(list);
  }

  // Marks the part of a text at the given position, without a position the
  // element holds plain text again. Built from text nodes, not HTML: labels
  // of other plugins stay text.
  static mark(element, at, length) {
    const text = element.textContent;
    if (at < 0) {
      element.textContent = text;
      return;
    }

    const mark = document.createElement('mark');
    mark.textContent = text.slice(at, at + length);
    element.replaceChildren(text.slice(0, at), mark, text.slice(at + length));
  }
}

if (typeof window !== 'undefined' && window.Stimulus) {
  window.Stimulus.register('additionals-tiles-search', AdditionalsTilesSearchController);
}

export default AdditionalsTilesSearchController;
