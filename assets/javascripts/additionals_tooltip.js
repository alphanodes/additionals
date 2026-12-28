/* exported AdditionalsTooltip */
// Styled tooltips without jQuery UI, alike in Redmine 7.0 and 7.1. They show
// the content of the hovered or focused element above it, after a short
// delay, as a popover in the top layer (above modal dialogs too):
//
// * data-tooltip: a text
// * data-tooltip-html: HTML, rendered by the server and escaped there
// * data-tooltip-class: classes of the tooltip, e.g. for its own layout
// * data-tooltip-follow: the tooltip follows the pointer
//
// Redmine 7.1 gives every element with a title such a tooltip itself
// (its tooltip controller, which this one is modeled on).
const AdditionalsTooltip = (() => {
  const SHOW_DELAY = 400;
  const GAP = 5;
  const POINTER_GAP = 15;
  const TOOLTIP_ID = 'additionals-tooltip';
  const CONTENT = '[data-tooltip], [data-tooltip-html]';

  // Browsers without popovers (as for the tooltip of Redmine 7.1) keep their
  // own tooltip of a title
  const supported = typeof HTMLElement.prototype.showPopover === 'function';

  // TODO(Redmine 7.0 EOL): remove with titleTooltips, Redmine 7.1 shows the
  // tooltip of a title itself. Redmine 7.0 does it with jQuery UI, only for
  // the elements on the page when it loads: elements loaded later would need
  // setupHoverTooltips each, so this one takes over every title.
  const titleTooltips = supported && typeof window.setupHoverTooltips === 'function' &&
    typeof window.jQuery?.fn?.tooltip === 'function';
  if (titleTooltips) {
    window.setupHoverTooltips = () => {};
    window.removeHoverTooltips = () => {};
  }
  const selector = titleTooltips ? `${CONTENT}, [title]` : CONTENT;

  let tooltip = null;
  let current = null;
  let timer = null;
  // TODO(Redmine 7.0 EOL): always noted. The element with a title under the
  // pointer or focus, noted before the tooltip of Redmine 7.1 takes the title.
  let titled = null;
  const observer = new MutationObserver(() => {
    if (current && !current.element.isConnected) { hide(); }
  });

  function tooltipElement() {
    if (!tooltip?.isConnected) {
      tooltip = document.createElement('div');
      tooltip.id = TOOLTIP_ID;
      tooltip.setAttribute('role', 'tooltip');
      tooltip.popover = 'manual';
      document.body.appendChild(tooltip);
    }
    return tooltip;
  }

  function contentOf(element) {
    if (element.dataset.tooltipHtml) { return { html: element.dataset.tooltipHtml }; }

    return { text: element.dataset.tooltip || element.getAttribute('title') || '' };
  }

  function show(event) {
    if (!(event.target instanceof Element)) { return; }

    // like Redmine 7.1: a title of the class no-tooltip keeps the tooltip of
    // the browser, also inside an element with a title
    const element = event.target.closest(selector);
    // the innermost tooltip wins, as with Redmine 7.0: a title inside an
    // element with content of its own is left to Redmine 7.1 alone
    if (titled && element?.contains(titled)) {
      hide();
      return;
    }
    if (current?.element.contains(event.target)) { return; }
    if (!element || (!element.matches(CONTENT) && element.classList.contains('no-tooltip'))) { return; }

    const content = contentOf(element);
    if (!(content.html || content.text).trim()) { return; }

    hide();
    current = {
      element,
      content,
      title: element.getAttribute('title'),
      describedBy: element.getAttribute('aria-describedby'),
      pointer: event.type === 'mouseover' ? { x: event.clientX, y: event.clientY } : null,
    };
    // the browser would show its own tooltip as well
    element.removeAttribute('title');
    observer.observe(document.body, { childList: true, subtree: true });
    timer = setTimeout(open, SHOW_DELAY);
  }

  function leave(event) {
    if (!current) { return; }

    const { element } = current;
    if (!element.contains(event.target) || element.contains(event.relatedTarget)) { return; }

    hide();
  }

  function hide() {
    clearTimeout(timer);
    observer.disconnect();
    if (!current) { return; }

    const { element, title, describedBy } = current;
    current = null;
    document.removeEventListener('scroll', hide, { capture: true });
    document.removeEventListener('mousemove', follow);
    if (tooltip?.matches(':popover-open')) { tooltip.hidePopover(); }
    if (title !== null && !element.hasAttribute('title')) { element.setAttribute('title', title); }
    if (describedBy) {
      element.setAttribute('aria-describedby', describedBy);
    } else {
      element.removeAttribute('aria-describedby');
    }
  }

  function open() {
    const { element, content, describedBy } = current;
    const popover = tooltipElement();
    popover.className = ['additionals-tooltip', content.html && 'additionals-tooltip-html', element.dataset.tooltipClass]
      .filter(Boolean).join(' ');
    if (content.html) {
      popover.innerHTML = content.html;
    } else {
      popover.textContent = content.text;
    }
    popover.showPopover();
    // the tooltip does not follow the element when the page or a container is scrolled
    document.addEventListener('scroll', hide, { capture: true, passive: true });
    if ('tooltipFollow' in element.dataset) { document.addEventListener('mousemove', follow); }
    element.setAttribute('aria-describedby', [describedBy, TOOLTIP_ID].filter(Boolean).join(' '));
    position();
  }

  function follow(event) {
    current.pointer = { x: event.clientX, y: event.clientY };
    position();
  }

  // Centers the tooltip above the element, or below it when there is no room
  // above. One that follows the pointer sits below it, or above it at the
  // bottom of the window. It stays within the width of the window.
  function position() {
    const { element, pointer } = current;
    // measured at the left edge, where its width is not limited by the previous position
    tooltip.style.left = '0px';
    tooltip.style.top = '0px';
    const { width, height } = tooltip.getBoundingClientRect();
    const maxLeft = document.documentElement.clientWidth - width;
    let left;
    let top;
    if ('tooltipFollow' in element.dataset && pointer) {
      left = pointer.x;
      top = pointer.y + POINTER_GAP + height <= window.innerHeight ? pointer.y + POINTER_GAP : pointer.y - POINTER_GAP - height;
    } else {
      const target = (!element.getClientRects().length && current.place) || element.getBoundingClientRect();
      left = target.left + ((target.width - width) / 2);
      top = target.top - height - GAP >= 0 ? target.top - height - GAP : target.bottom + GAP;
    }
    tooltip.style.left = `${Math.max(0, Math.min(left, maxLeft))}px`;
    tooltip.style.top = `${Math.max(0, top)}px`;
  }

  if (supported) {
    // The tooltip of Redmine 7.1 (on body) takes the title of the element it
    // shows before show runs: the element with a title is noted before
    if (!titleTooltips) {
      const noteTitled = (event) => {
        titled = event.target instanceof Element ? event.target.closest('[title]') : null;
      };
      document.addEventListener('mouseover', noteTitled, true);
      document.addEventListener('focusin', noteTitled, true);
    }
    document.addEventListener('mouseover', show);
    document.addEventListener('focusin', show);
    document.addEventListener('mouseout', leave);
    document.addEventListener('focusout', leave);
    document.addEventListener('keydown', (event) => {
      if (event.key === 'Escape') { hide(); }
    });
  }

  // Closes the tooltip of the element, before its title changes: closing gives
  // back the title the tooltip took. Redmine 7.1 closes its own tooltip when
  // the pointer leaves the element, which is told here.
  function release(element) {
    element.dispatchEvent(new MouseEvent('mouseout', { bubbles: true, relatedTarget: null }));
    if (current?.element === element) { hide(); }
  }

  return {
    titleTooltips,
    release,

    // Shows a text at once, e.g. the confirmation of a click, and hides it
    // after the duration. The place (a DOMRect) is where the element was, for
    // one that may be hidden meanwhile, e.g. an entry of the context menu
    flash(element, text, duration = 2000, place = null) {
      if (!supported) { return; }

      release(element);
      hide();
      current = {
        element,
        content: { text },
        title: element.getAttribute('title'),
        describedBy: element.getAttribute('aria-describedby'),
        pointer: null,
        place,
      };
      element.removeAttribute('title');
      observer.observe(document.body, { childList: true, subtree: true });
      open();
      const shown = current;
      timer = setTimeout(() => { if (current === shown) { hide(); } }, duration);
    },

    hide,
  };
})();

window.AdditionalsTooltip = AdditionalsTooltip;
