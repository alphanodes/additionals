import { Controller } from '@hotwired/stimulus';

// Lets the user reorder the child elements (e.g. rows of a tbody) by dragging
// their handle, alike in Redmine 7.0 and 7.1. While dragging, the element
// floats with the pointer and a placeholder moves through the list to where it
// lands; the element itself moves only once, on drop. So controllers inside it
// (e.g. a chart of a dashboard block) connect again only then, not with every
// slot it passes. Escape puts it back.
//
// Lists with the same group value exchange elements, e.g. the columns of a
// dashboard. The list that receives an element dispatches
// additionals-sortable:update when the order changed, with detail.item and
// detail.from (the list it came from).
const DRAG_THRESHOLD = 3;
const SCROLL_MARGIN = 40;
const SCROLL_SPEED = 10;
const IDENTIFIER = 'additionals-sortable';
const LIST = `[data-controller~="${IDENTIFIER}"]`;

class AdditionalsSortableController extends Controller {
  static values = {
    handle: { type: String, default: '.sort-handle' },
    items: String,
    group: String,
  };

  connect() {
    this.onPointerDown = this.onPointerDown.bind(this);
    this.onPointerMove = this.onPointerMove.bind(this);
    this.onPointerUp = this.onPointerUp.bind(this);
    this.onKeydown = this.onKeydown.bind(this);
    this.cancel = this.cancel.bind(this);
    this.element.addEventListener('pointerdown', this.onPointerDown);
  }

  disconnect() {
    this.element.removeEventListener('pointerdown', this.onPointerDown);
    this.finish();
  }

  onPointerDown(event) {
    if (!event.isPrimary || event.button !== 0 || this.drag) { return; }

    const handle = event.target.closest(this.handleValue);
    if (!handle || handle.closest(LIST) !== this.element) { return; }

    const item = this.itemOf(handle, this.element);
    if (!item) { return; }

    event.preventDefault();
    this.drag = {
      item,
      from: this.element,
      startX: event.clientX,
      startY: event.clientY,
      started: false,
    };
    document.addEventListener('pointermove', this.onPointerMove);
    document.addEventListener('pointerup', this.onPointerUp);
    document.addEventListener('pointercancel', this.cancel);
    document.addEventListener('keydown', this.onKeydown);
  }

  onPointerMove(event) {
    const { drag } = this;
    drag.x = event.clientX;
    drag.y = event.clientY;
    if (!drag.started) {
      if (Math.hypot(drag.x - drag.startX, drag.y - drag.startY) < DRAG_THRESHOLD) { return; }

      this.start();
    }
    this.reposition();
    this.autoScroll();
  }

  // Puts a placeholder of the size of the element in its place and lets the
  // element float above the page
  start() {
    const { drag } = this;
    const { item } = drag;
    const rect = item.getBoundingClientRect();
    drag.started = true;
    drag.rect = rect;
    drag.offsetX = drag.startX - rect.left;
    drag.offsetY = drag.startY - rect.top;
    drag.styles = new Map([item, ...item.children].map((element) => [element, element.getAttribute('style')]));
    drag.placeholder = this.placeholderFor(item, rect);
    item.before(drag.placeholder);

    // the cells of a table row keep their width outside of the table
    if (item.tagName === 'TR') {
      const widths = Array.from(item.children).map((cell) => cell.getBoundingClientRect().width);
      Array.from(item.children).forEach((cell, index) => {
        Object.assign(cell.style, { boxSizing: 'border-box', width: `${widths[index]}px` });
      });
      Object.assign(item.style, { display: 'table', tableLayout: 'fixed' });
    }
    Object.assign(item.style, {
      position: 'fixed',
      boxSizing: 'border-box',
      width: `${rect.width}px`,
      height: `${rect.height}px`,
      margin: '0',
    });
    item.classList.add('additionals-sortable-item-dragging');
    document.documentElement.classList.add('additionals-sortable-dragging');
  }

  placeholderFor(item, rect) {
    const placeholder = document.createElement(item.tagName);
    placeholder.className = 'additionals-sortable-placeholder';
    placeholder.style.height = `${rect.height}px`;
    placeholder.style.margin = window.getComputedStyle(item).margin;
    if (item.tagName === 'TR') {
      const cell = document.createElement('td');
      cell.colSpan = Array.from(item.children).reduce((sum, child) => sum + (child.colSpan || 1), 0);
      placeholder.append(cell);
    }
    return placeholder;
  }

  onPointerUp() {
    const { item, from, placeholder, started } = this.drag;
    if (!started) {
      this.finish();
      return;
    }

    const list = placeholder.parentElement;
    const moved = placeholder.previousElementSibling !== item && placeholder.nextElementSibling !== item;
    if (moved) { placeholder.replaceWith(item); }
    this.finish();
    if (moved) { this.dispatch('update', { target: list, detail: { item, from } }); }
  }

  onKeydown(event) {
    if (event.key === 'Escape') { this.cancel(); }
  }

  cancel() {
    this.finish();
  }

  finish() {
    if (!this.drag) { return; }

    const { item, placeholder, styles } = this.drag;
    cancelAnimationFrame(this.scrollFrame);
    this.scrollFrame = null;
    placeholder?.remove();
    styles?.forEach((style, element) => {
      if (style === null) {
        element.removeAttribute('style');
      } else {
        element.setAttribute('style', style);
      }
    });
    item.classList.remove('additionals-sortable-item-dragging');
    document.documentElement.classList.remove('additionals-sortable-dragging');
    document.removeEventListener('pointermove', this.onPointerMove);
    document.removeEventListener('pointerup', this.onPointerUp);
    document.removeEventListener('pointercancel', this.cancel);
    document.removeEventListener('keydown', this.onKeydown);
    this.drag = null;
  }

  // Moves the placeholder before the first other element whose middle is
  // below the pointer
  reposition() {
    const { item, placeholder, x, y } = this.drag;
    const list = this.listAt(x, y) || placeholder.parentElement;
    const items = this.itemsOf(list).filter((element) => element !== item);
    const next = items.find((element) => {
      const rect = element.getBoundingClientRect();
      return y < rect.top + (rect.height / 2);
    });
    if (next) {
      if (placeholder.nextElementSibling !== next) { list.insertBefore(placeholder, next); }
    } else if (items.length === 0) {
      if (placeholder.parentElement !== list) { list.appendChild(placeholder); }
    } else {
      const last = items[items.length - 1];
      if (last.nextElementSibling !== placeholder) { last.after(placeholder); }
    }
    this.followPointer();
  }

  // Keeps the element under the pointer where it was taken. Lists without a
  // group are vertical, there the element follows the pointer only up and down.
  followPointer() {
    const { item, rect, x, y, offsetX, offsetY } = this.drag;
    item.style.left = `${this.groupValue ? x - offsetX : rect.left}px`;
    item.style.top = `${y - offsetY}px`;
  }

  listAt(x, y) {
    if (!this.groupValue) { return this.element; }

    const list = document.elementFromPoint(x, y)?.closest(LIST);
    return list?.dataset.additionalsSortableGroupValue === this.groupValue ? list : null;
  }

  itemsOf(list) {
    const selector = list.dataset.additionalsSortableItemsValue;
    return Array.from(list.children)
      .filter((element) => !element.classList.contains('additionals-sortable-placeholder') && (!selector || element.matches(selector)));
  }

  itemOf(handle, list) {
    let element = handle;
    while (element && element.parentElement !== list) { element = element.parentElement; }
    return element && this.itemsOf(list).includes(element) ? element : null;
  }

  // Scrolls the page while the pointer is near the top or bottom of the window
  autoScroll() {
    if (this.scrollFrame) { return; }

    const step = () => {
      const { y } = this.drag;
      let dy = 0;
      if (y < SCROLL_MARGIN) {
        dy = -SCROLL_SPEED;
      } else if (y > window.innerHeight - SCROLL_MARGIN) {
        dy = SCROLL_SPEED;
      }
      if (dy === 0) {
        this.scrollFrame = null;
        return;
      }

      window.scrollBy(0, dy);
      this.reposition();
      this.scrollFrame = requestAnimationFrame(step);
    };
    step();
  }
}

if (typeof window !== 'undefined' && window.Stimulus) {
  window.Stimulus.register(IDENTIFIER, AdditionalsSortableController);
}

export default AdditionalsSortableController;
