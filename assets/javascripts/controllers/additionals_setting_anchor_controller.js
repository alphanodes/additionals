import { Controller } from '@hotwired/stimulus';

// The page of a tile opened for one of its settings (#setting-<key>, from the
// search of the extended settings): scrolls to the field, marks its row and
// focuses the field. A list sends a hidden empty value first, the field
// shown is the first one that is not hidden.
class AdditionalsSettingAnchorController extends Controller {
  connect() {
    const key = AdditionalsSettingAnchorController.key(window.location.hash);
    const field = key && this.field(key);
    if (!field) {
      return;
    }

    const row = field.closest('p, .form-field, fieldset') || field;
    row.classList.add('additionals-setting-found');
    row.scrollIntoView({ block: 'center' });
    field.focus({ preventScroll: true });
  }

  field(key) {
    const name = `settings[${key}]`;
    return Array.from(this.element.querySelectorAll('[name]'))
      .find((field) => field.type !== 'hidden' && (field.name === name || field.name.startsWith(`${name}[`)));
  }

  static key(hash) {
    const match = /^#setting-([\w-]+)$/.exec(hash || '');
    return match ? match[1] : null;
  }
}

if (typeof window !== 'undefined' && window.Stimulus) {
  window.Stimulus.register('additionals-setting-anchor', AdditionalsSettingAnchorController);
}

export default AdditionalsSettingAnchorController;
