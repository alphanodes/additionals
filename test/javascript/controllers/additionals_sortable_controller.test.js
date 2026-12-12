import { describe, it, expect, beforeAll, afterAll, afterEach, vi } from 'vitest';
import { Application, Controller } from '@hotwired/stimulus';
import AdditionalsSortableController from '../../../assets/javascripts/controllers/additionals_sortable_controller.js';

const ROW_HEIGHT = 20;
// below the margin at the top of the window where the page scrolls while dragging
const TOP = 100;
let application;

// jsdom has no layout: each item is a row of ROW_HEIGHT below the previous one
// of its list from TOP on, a list of a group is a column of 100px. The dragged
// item floats above the page, out of the rows.
function layOut() {
  document.querySelectorAll('[data-controller~="additionals-sortable"]').forEach((list, column) => {
    Array.from(list.children).filter((element) => element.style.position !== 'fixed').forEach((item, row) => {
      item.getBoundingClientRect = () => ({ left: column * 100, top: TOP + (row * ROW_HEIGHT), width: 100, height: ROW_HEIGHT });
    });
  });
}

async function render(html) {
  document.body.innerHTML = html;
  layOut();
  await Promise.resolve();
}

const texts = (list = document.querySelector('[data-controller~="additionals-sortable"]')) => Array.from(list.children).map((item) => item.textContent);
const item = (text) => Array.from(document.querySelectorAll('li')).find((element) => element.textContent === text);
const pointer = (type, target, x, y) => target.dispatchEvent(new MouseEvent(type, { bubbles: true, button: 0, clientX: x, clientY: y }));

// Takes the handle of an item and moves the pointer to x/y
function drag(text, x, y) {
  const handle = item(text).querySelector('.sort-handle');
  const start = item(text).getBoundingClientRect();
  pointer('pointerdown', handle, start.left + 5, start.top + 5);
  pointer('pointermove', document, x, y);
  layOut();
}

describe('AdditionalsSortableController', () => {
  beforeAll(() => {
    // pointer events of jsdom are mouse events, the primary pointer
    Object.defineProperty(MouseEvent.prototype, 'isPrimary', { value: true, configurable: true });
    window.requestAnimationFrame = () => 0;
    window.cancelAnimationFrame = () => {};
    application = Application.start();
    application.register('additionals-sortable', AdditionalsSortableController);
  });

  afterAll(() => {
    application.stop();
    delete MouseEvent.prototype.isPrimary;
  });

  afterEach(() => {
    document.body.innerHTML = '';
    delete document.elementFromPoint;
  });

  const list = `
    <ul data-controller="additionals-sortable">
      <li><span class="sort-handle"></span>One</li><li><span class="sort-handle"></span>Two</li><li><span class="sort-handle"></span>Three</li>
    </ul>`;

  it('moves a dragged item to the pointer and tells the list', async () => {
    await render(list);
    const update = vi.fn();
    document.addEventListener('additionals-sortable:update', update, { once: true });

    drag('One', 5, 155);
    pointer('pointerup', document, 5, 155);

    expect([texts(), update.mock.calls.length, update.mock.calls[0][0].detail.item.textContent]).toEqual([['Two', 'Three', 'One'], 1, 'One']);
  });

  it('marks the page and the item while dragging and clears both after', async () => {
    await render(list);
    drag('One', 5, 135);
    const during = [document.documentElement.classList.contains('additionals-sortable-dragging'), item('One').classList.contains('additionals-sortable-item-dragging')];
    pointer('pointerup', document, 5, 135);

    expect([during, document.documentElement.classList.contains('additionals-sortable-dragging'), item('One').getAttribute('style')])
      .toEqual([[true, true], false, null]);
  });

  // a chart inside a dashboard block would be drawn again with every slot
  it('keeps the dragged item in place while a placeholder moves to where it lands', async () => {
    await render(list);
    drag('One', 5, 155);

    const placeholder = document.querySelector('.additionals-sortable-placeholder');

    expect([texts(), placeholder.previousElementSibling.textContent, item('One').style.position])
      .toEqual([['One', 'Two', 'Three', ''], 'Three', 'fixed']);

    pointer('pointerup', document, 5, 155);

    expect([texts(), document.querySelector('.additionals-sortable-placeholder')]).toEqual([['Two', 'Three', 'One'], null]);
  });

  it('connects the controllers inside the item again only once, on drop', async () => {
    const connects = vi.fn();
    application.register('probe', class extends Controller { connect() { connects(); } });
    await render(`
      <ul data-controller="additionals-sortable">
        <li><span class="sort-handle"></span><span data-controller="probe"></span>One</li><li><span class="sort-handle"></span>Two</li><li><span class="sort-handle"></span>Three</li>
      </ul>`);
    await Promise.resolve();
    connects.mockClear();

    drag('One', 5, 135);
    await Promise.resolve();
    pointer('pointermove', document, 5, 155);
    await Promise.resolve();
    pointer('pointerup', document, 5, 155);
    await Promise.resolve();

    expect([texts(), connects.mock.calls.length]).toEqual([['Two', 'Three', 'One'], 1]);
  });

  it('puts the item back with Escape', async () => {
    await render(list);
    const update = vi.fn();
    document.addEventListener('additionals-sortable:update', update);

    drag('One', 5, 155);
    document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape' }));
    pointer('pointerup', document, 5, 155);
    document.removeEventListener('additionals-sortable:update', update);

    expect([texts(), update.mock.calls.length]).toEqual([['One', 'Two', 'Three'], 0]);
  });

  it('puts the item back when the browser cancels the drag', async () => {
    await render(list);
    drag('One', 5, 155);
    pointer('pointercancel', document, 5, 155);

    expect([texts(), document.documentElement.classList.contains('additionals-sortable-dragging')]).toEqual([['One', 'Two', 'Three'], false]);
  });

  it('tells nothing when the item lands where it was', async () => {
    await render(list);
    const update = vi.fn();
    document.addEventListener('additionals-sortable:update', update);

    drag('Two', 5, 125);
    pointer('pointerup', document, 5, 125);
    document.removeEventListener('additionals-sortable:update', update);

    expect([texts(), update.mock.calls.length]).toEqual([['One', 'Two', 'Three'], 0]);
  });

  it('moves nothing when the pointer does not start on a handle', async () => {
    await render(list);
    pointer('pointerdown', item('One'), 5, 105);
    pointer('pointermove', document, 5, 155);
    pointer('pointerup', document, 5, 155);

    expect(texts()).toEqual(['One', 'Two', 'Three']);
  });

  it('moves an item to another list of its group, which tells it came from the first', async () => {
    await render(`
      <ul id="left" data-controller="additionals-sortable" data-additionals-sortable-group-value="dashboard">
        <li><span class="sort-handle"></span>One</li><li><span class="sort-handle"></span>Two</li>
      </ul>
      <ul id="right" data-controller="additionals-sortable" data-additionals-sortable-group-value="dashboard">
        <li><span class="sort-handle"></span>Three</li>
      </ul>`);
    const right = document.getElementById('right');
    document.elementFromPoint = (x) => (x >= 100 ? right : document.getElementById('left'));
    const update = vi.fn();
    document.addEventListener('additionals-sortable:update', update, { once: true });

    drag('One', 105, 125);
    pointer('pointerup', document, 105, 125);
    const { target, detail } = update.mock.calls[0][0];

    expect([texts(document.getElementById('left')), texts(right), target.id, detail.from.id]).toEqual([['Two'], ['Three', 'One'], 'right', 'left']);
  });
});
