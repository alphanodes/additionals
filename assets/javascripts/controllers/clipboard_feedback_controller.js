/* global updateSVGIcon */
import { Controller } from '@hotwired/stimulus';

class ClipboardFeedbackController extends Controller {
  static values = {
    text: String,
    url: String,
    errorLabel: String,
    copiedLabel: String,
    originalTitle: String,
  };

  copy(event) {
    event.preventDefault();

    if (!this.textValue && !this.hasUrlValue) {
      return;
    }

    // The context menu closes with the click
    const place = this.element.getBoundingClientRect();
    const copied = this.hasUrlValue ? this.copyFromUrl() : this.copyToClipboard(this.textValue);
    copied
      .then(() => this.showFeedback())
      .catch(() => this.showError(place));
  }

  // -- Feedback --

  showFeedback() {
    const icon = this.element.querySelector('svg.icon-svg');

    if (icon) {
      this.showIconFeedback();
    } else if (this.hasCopiedLabelValue) {
      this.showTooltipFeedback();
    }

    this.closeDropdown();
  }

  showIconFeedback() {
    if (typeof updateSVGIcon === 'function') {
      // Remember the icon only once: a second click within the timeout would read the checkmark
      const href = this.element.querySelector('svg.icon-svg use')?.getAttribute('href') || '';
      this.originalIcon ??= href.split('#icon--')[1] || 'copy';
      updateSVGIcon(this.element, 'checked');
      setTimeout(() => updateSVGIcon(this.element, this.originalIcon), 2000);
    }
  }

  showTooltipFeedback() {
    window.AdditionalsTooltip?.flash(this.element, this.copiedLabelValue, 2000);
  }

  showError(place) {
    console.error('Failed to copy to clipboard');
    if (this.hasErrorLabelValue) {
      window.AdditionalsTooltip?.flash(this.element, this.errorLabelValue, 4000, place);
    }
  }

  // -- Helpers --

  // Loads the text on click, it is not part of the page
  copyFromUrl() {
    const text = AdditionalsHelpers.fetchJSON(this.urlValue, { method: 'POST' }).then((data) => data.text);

    // Safari allows writing only within the click itself: it takes the promise
    // of the text right away and waits for it
    if (navigator.clipboard?.write && typeof ClipboardItem !== 'undefined') {
      const blob = text.then((value) => new Blob([value], { type: 'text/plain' }));
      return navigator.clipboard.write([new ClipboardItem({ 'text/plain': blob })]);
    }

    return text.then((value) => this.copyToClipboard(value));
  }

  copyToClipboard(text) {
    if (navigator.clipboard) {
      return navigator.clipboard.writeText(text);
    }

    // Fallback for older browsers
    if (typeof window.copyToClipboard === 'function') {
      return window.copyToClipboard(text);
    }

    return Promise.reject(new Error('Clipboard API not available'));
  }

  closeDropdown() {
    const dropdown = this.element.closest('.drdn.expanded');
    if (dropdown) {
      dropdown.classList.remove('expanded');
    }
  }
}

if (typeof window !== 'undefined' && window.Stimulus) {
  window.Stimulus.register('clipboard-feedback', ClipboardFeedbackController);
}

export default ClipboardFeedbackController;
