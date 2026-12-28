import { describe, it, expect, beforeAll, beforeEach, afterEach, vi } from 'vitest';
import { readFileSync } from 'fs';
import { resolve } from 'path';

// Redmine 7.1, which shows the tooltip of a title itself
const scriptContent = readFileSync(resolve(__dirname, '../../assets/javascripts/additionals_tooltip.js'), 'utf-8');

describe('additionals_tooltip.js', () => {
  beforeAll(() => {
    // indirect eval runs it in global scope, like a classic script
    const globalEval = eval; // eslint-disable-line no-eval
    globalEval(scriptContent);
  });

  beforeEach(() => {
    vi.useFakeTimers();
  });

  afterEach(() => {
    window.AdditionalsTooltip.hide();
    vi.useRealTimers();
    vi.restoreAllMocks();
    document.body.innerHTML = '';
  });

  const tooltip = () => document.getElementById('additionals-tooltip');
  const shown = () => (tooltip()?.matches(':popover-open') ? tooltip().innerHTML : null);
  const render = (html) => {
    document.body.innerHTML = html;
    return document.body.firstElementChild;
  };
  const pointAt = (element) => element.dispatchEvent(new MouseEvent('mouseover', { bubbles: true }));
  const leave = (element) => element.dispatchEvent(new MouseEvent('mouseout', { bubbles: true, relatedTarget: document.body }));

  it('shows the text of data-tooltip after a short delay', () => {
    const element = render('<span data-tooltip="Hours &amp; <b>days</b>">8</span>');
    pointAt(element);

    expect(shown()).toBeNull();

    vi.advanceTimersByTime(400);

    expect([shown(), element.getAttribute('aria-describedby')]).toEqual(['Hours &amp; &lt;b&gt;days&lt;/b&gt;', 'additionals-tooltip']);
  });

  it('shows the HTML of data-tooltip-html with the classes of data-tooltip-class', () => {
    const element = render('<span data-tooltip-html="<h4>Week</h4>" data-tooltip-class="resource-tooltip">8</span>');
    pointAt(element);
    vi.advanceTimersByTime(400);

    expect([shown(), tooltip().className]).toEqual(['<h4>Week</h4>', 'additionals-tooltip additionals-tooltip-html resource-tooltip']);
  });

  it('shows the tooltip of an element inside the one with the content', () => {
    const element = render('<div data-tooltip="Done"><svg><rect></rect></svg></div>');
    pointAt(element.querySelector('rect'));
    vi.advanceTimersByTime(400);

    expect(shown()).toBe('Done');
  });

  it('leaves a title to Redmine', () => {
    const element = render('<span title="Name">N</span>');
    pointAt(element);
    vi.advanceTimersByTime(400);

    expect([shown(), element.title]).toEqual([null, 'Name']);
  });

  it('leaves a title inside an element with content to Redmine alone', () => {
    // the tooltip of Redmine 7.1 on body takes the title at once
    const takeTitle = (event) => event.target.closest('[title]')?.removeAttribute('title');
    document.body.addEventListener('mouseover', takeTitle);
    const element = render('<div data-tooltip="Holiday"><span>Mo</span> <span title="Approved">✓</span></div>');
    const icon = element.querySelector('[title]');
    pointAt(element.querySelector('span'));
    vi.advanceTimersByTime(400);

    expect(shown()).toBe('Holiday');

    pointAt(icon);
    vi.advanceTimersByTime(400);
    document.body.removeEventListener('mouseover', takeTitle);

    expect(shown()).toBeNull();
  });

  it('hides the tooltip of an element the pointer leaves', () => {
    const element = render('<span data-tooltip="Done">N</span>');
    pointAt(element);
    vi.advanceTimersByTime(400);

    expect(shown()).toBe('Done');

    leave(element);

    expect([shown(), element.hasAttribute('aria-describedby')]).toEqual([null, false]);
  });

  it('shows the tooltip of a focused element and hides it when the focus leaves', () => {
    const element = render('<button data-tooltip="Done">N</button>');
    element.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
    vi.advanceTimersByTime(400);

    expect(shown()).toBe('Done');

    element.dispatchEvent(new FocusEvent('focusout', { bubbles: true, relatedTarget: document.body }));

    expect(shown()).toBeNull();
  });

  it('hides the tooltip when the page scrolls', () => {
    const element = render('<span data-tooltip="Done">N</span>');
    pointAt(element);
    vi.advanceTimersByTime(400);
    document.dispatchEvent(new Event('scroll'));

    expect(shown()).toBeNull();
  });

  it('closes the tooltip of an element on release', () => {
    const element = render('<span data-tooltip="Done">N</span>');
    pointAt(element);
    vi.advanceTimersByTime(400);
    window.AdditionalsTooltip.release(element);

    expect(shown()).toBeNull();
  });

  it('shows no tooltip when the pointer leaves before the delay', () => {
    const element = render('<span data-tooltip="Done">N</span>');
    pointAt(element);
    leave(element);
    vi.advanceTimersByTime(400);

    expect(shown()).toBeNull();
  });

  it('hides the tooltip of an element that leaves the page', async () => {
    const element = render('<div><span data-tooltip="Done">N</span></div>');
    pointAt(element.firstElementChild);
    vi.advanceTimersByTime(400);
    element.firstElementChild.remove();
    await Promise.resolve();

    expect(shown()).toBeNull();
  });

  it('hides the tooltip with Escape', () => {
    const element = render('<span data-tooltip="Done">N</span>');
    pointAt(element);
    vi.advanceTimersByTime(400);
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));

    expect(shown()).toBeNull();
  });

  it('places a tooltip that follows the pointer below it', () => {
    // jsdom has no layout: a window of 1000px
    vi.spyOn(document.documentElement, 'clientWidth', 'get').mockReturnValue(1000);
    const element = render('<span data-tooltip="Done" data-tooltip-follow>N</span>');
    element.dispatchEvent(new MouseEvent('mouseover', { bubbles: true, clientX: 40, clientY: 50 }));
    vi.advanceTimersByTime(400);
    document.dispatchEvent(new MouseEvent('mousemove', { clientX: 60, clientY: 70 }));

    expect([tooltip().style.left, tooltip().style.top]).toEqual(['60px', '85px']);
  });

  it('flashes a text at once and hides it after the duration', () => {
    const element = render('<button title="Copy">C</button>');
    window.AdditionalsTooltip.flash(element, 'Copied', 2000);

    expect([shown(), element.hasAttribute('title')]).toEqual(['Copied', false]);

    vi.advanceTimersByTime(2000);

    expect([shown(), element.title]).toEqual([null, 'Copy']);
  });

  it('flashes at the former place of an element hidden meanwhile', () => {
    const element = render('<a>Copy</a>');
    window.AdditionalsTooltip.flash(element, 'Failed', 2000, { left: 200, top: 300, bottom: 320, width: 100 });

    expect(tooltip().style.top).not.toBe('0px');
    expect(parseFloat(tooltip().style.top)).toBeGreaterThan(200);
  });
});
