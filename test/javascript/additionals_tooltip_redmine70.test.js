import { describe, it, expect, beforeAll, beforeEach, afterEach, vi } from 'vitest';
import { readFileSync } from 'fs';
import { resolve } from 'path';

// TODO(Redmine 7.0 EOL): remove, Redmine 7.1 shows the tooltip of a title itself
const scriptContent = readFileSync(resolve(__dirname, '../../assets/javascripts/additionals_tooltip.js'), 'utf-8');

describe('additionals_tooltip.js with Redmine 7.0', () => {
  const coreSetup = vi.fn();

  beforeAll(() => {
    // the jQuery UI tooltips of Redmine 7.0 (application-legacy.js)
    window.jQuery = { fn: { tooltip() {} } };
    window.setupHoverTooltips = coreSetup;
    window.removeHoverTooltips = vi.fn();
    const globalEval = eval; // eslint-disable-line no-eval
    globalEval(scriptContent);
  });

  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    window.AdditionalsTooltip.hide();
    vi.useRealTimers();
    document.body.innerHTML = '';
  });

  const shown = () => {
    const tooltip = document.getElementById('additionals-tooltip');
    return tooltip?.matches(':popover-open') ? tooltip.textContent : null;
  };
  const pointAt = (element) => element.dispatchEvent(new MouseEvent('mouseover', { bubbles: true }));

  it('takes over the tooltips of Redmine', () => {
    window.setupHoverTooltips();
    window.removeHoverTooltips();

    expect([window.AdditionalsTooltip.titleTooltips, coreSetup.mock.calls.length]).toEqual([true, 0]);
  });

  it('shows the title of any element, also one loaded later', () => {
    document.body.innerHTML = '<span title="Name">N</span>';
    const element = document.body.firstElementChild;
    pointAt(element);
    vi.advanceTimersByTime(400);

    expect([shown(), element.hasAttribute('title')]).toEqual(['Name', false]);
  });

  it('gives the title back when the pointer leaves', () => {
    document.body.innerHTML = '<span title="Name">N</span>';
    const element = document.body.firstElementChild;
    pointAt(element);
    vi.advanceTimersByTime(400);
    element.dispatchEvent(new MouseEvent('mouseout', { bubbles: true, relatedTarget: document.body }));

    expect([shown(), element.title]).toEqual([null, 'Name']);
  });

  // like Redmine 7.1, also inside an element with a title
  it('leaves an element with the class no-tooltip to the browser', () => {
    document.body.innerHTML = '<div title="Box"><span class="no-tooltip" title="Name">N</span></div>';
    pointAt(document.querySelector('span'));
    vi.advanceTimersByTime(400);

    expect(shown()).toBeNull();
  });
});
