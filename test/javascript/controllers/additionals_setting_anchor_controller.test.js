import { describe, it, expect, beforeEach, afterEach, vi } from 'vitest';
import AdditionalsSettingAnchorController from '../../../assets/javascripts/controllers/additionals_setting_anchor_controller.js';

describe('AdditionalsSettingAnchorController', () => {
  let scroll;

  const connect = (hash) => {
    window.location.hash = hash;
    const controller = new AdditionalsSettingAnchorController();
    Object.defineProperty(controller, 'element', { value: document.querySelector('form') });
    controller.connect();
  };

  beforeEach(() => {
    document.body.innerHTML = `
      <form>
        <p id="name"><label for="settings_company_name">Company name</label>
          <input type="text" name="settings[company_name]" id="settings_company_name"></p>
        <p id="list"><input type="hidden" name="settings[issue_status_x][]" value="">
          <select name="settings[issue_status_x][]" id="settings_issue_status_x" multiple></select></p>
      </form>`;
    scroll = vi.fn();
    Element.prototype.scrollIntoView = scroll;
  });

  afterEach(() => {
    window.location.hash = '';
  });

  it('marks the row of the setting, scrolls to it and focuses the field', () => {
    connect('#setting-company_name');

    const found = document.getElementById('name').classList.contains('additionals-setting-found');

    expect([found, scroll.mock.calls.length, document.activeElement.id]).toEqual([true, 1, 'settings_company_name']);
  });

  it('takes the field shown of a list, not its hidden empty value', () => {
    connect('#setting-issue_status_x');

    const found = document.getElementById('list').classList.contains('additionals-setting-found');

    expect([found, document.activeElement.id]).toEqual([true, 'settings_issue_status_x']);
  });

  it('does nothing for an unknown setting or another anchor', () => {
    connect('#setting-unknown');
    connect('#top');

    expect([document.querySelectorAll('.additionals-setting-found').length, scroll.mock.calls.length]).toEqual([0, 0]);
  });
});
