import { Controller } from '@hotwired/stimulus';

// Lets the user reorder the child elements (e.g. rows of a tbody) by dragging
// their handle, alike in Redmine 7.0 and 7.1, modeled on the sortable
// controller of Redmine 7.1. The dragged element itself moves through the list
// and follows the pointer, its slot shows where it lands. Escape puts it back.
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
      handle,
      from: this.element,
      nextSibling: item.nextSibling,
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

      drag.started = true;
      const rect = drag.handle.getBoundingClientRect();
      drag.offsetX = drag.startX - rect.left;
      drag.offsetY = drag.startY - rect.top;
      drag.item.classList.add('additionals-sortable-item-dragging');
      document.documentElement.classList.add('additionals-sortable-dragging');
    }
    this.reposition();
    this.autoScroll();
  }

  onPointerUp() {
    const { item, from, nextSibling, started } = this.drag;
    this.finish();
    if (!started) { return; }

    const list = item.parentElement;
    if (list === from && item.nextSibling === nextSibling) { return; }

    this.dispatch('update', { target: list, detail: { item, from } });
  }

  onKeydown(event) {
    if (event.key === 'Escape') { this.cancel(); }
  }

  cancel() {
    const { item, from, nextSibling } = this.drag;
    this.finish();
    from.insertBefore(item, nextSibling);
  }

  finish() {
    if (!this.drag) { return; }

    cancelAnimationFrame(this.scrollFrame);
    this.scrollFrame = null;
    this.drag.item.classList.remove('additionals-sortable-item-dragging');
    this.drag.item.style.transform = '';
    document.documentElement.classList.remove('additionals-sortable-dragging');
    document.removeEventListener('pointermove', this.onPointerMove);
    document.removeEventListener('pointerup', this.onPointerUp);
    document.removeEventListener('pointercancel', this.cancel);
    document.removeEventListener('keydown', this.onKeydown);
    this.drag = null;
  }

  // Inserts the dragged element before the first other element whose middle
  // is below the pointer
  reposition() {
    const { item, x, y } = this.drag;
    const list = this.listAt(x, y) || item.parentElement;
    const items = this.itemsOf(list).filter((element) => element !== item);
    const next = items.find((element) => {
      const rect = element.getBoundingClientRect();
      return y < rect.top + (rect.height / 2);
    });
    if (next) {
      if (item.nextElementSibling !== next) { list.insertBefore(item, next); }
    } else if (items.length === 0) {
      if (item.parentElement !== list) { list.appendChild(item); }
    } else {
      const last = items[items.length - 1];
      if (last.nextElementSibling !== item) { last.after(item); }
    }
    this.followPointer();
  }

  // Keeps the handle under the pointer, also when the element changes its
  // width in another list. Lists without a group are vertical, there the
  // element follows the pointer only up and down.
  followPointer() {
    const { item, handle, x, y, offsetX, offsetY } = this.drag;
    item.style.transform = '';
    const rect = handle.getBoundingClientRect();
    const dx = this.groupValue ? x - offsetX - rect.left : 0;
    const dy = y - offsetY - rect.top;
    item.style.transform = `translate(${dx}px, ${dy}px)`;
  }

  listAt(x, y) {
    if (!this.groupValue) { return this.element; }

    const list = document.elementFromPoint(x, y)?.closest(LIST);
    return list?.dataset.additionalsSortableGroupValue === this.groupValue ? list : null;
  }

  itemsOf(list) {
    const selector = list.dataset.additionalsSortableItemsValue;
    return Array.from(list.children).filter((element) => !selector || element.matches(selector));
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
