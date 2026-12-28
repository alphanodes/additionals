# Tooltips and Sorting

Redmine 7.1 no longer loads jQuery UI ([#44739](https://www.redmine.org/issues/44739)). `additionals` offers tooltips and drag and drop without it, alike in Redmine 7.0 and 7.1, so plugins need no jQuery UI and no distinction between the versions.

## Tooltips

An element with a `title` gets the styled tooltip of Redmine, also when it is loaded after the page. Redmine 7.1 does this itself. With Redmine 7.0, `additionals_tooltip.js` takes it over: `setupHoverTooltips` and `removeHoverTooltips` of Redmine do nothing then, and nothing needs to call them after loading content. Elements with the class `no-tooltip` keep the tooltip of the browser.

A tooltip with content of its own is set by data attributes:

| Attribute | Meaning |
| --- | --- |
| `data-tooltip` | a text, line breaks are kept |
| `data-tooltip-html` | HTML, rendered by the server and escaped there, never HTML a user wrote |
| `data-tooltip-class` | classes of the tooltip, e.g. for the layout of its HTML |
| `data-tooltip-follow` | the tooltip follows the pointer instead of standing above the element |

The helper `tooltip_html_data` sets them, the HTML escaped by the server. Never write a safe buffer into `data-tooltip-html` directly: Rails puts it into the attribute unescaped, the browser decodes it, and text escaped in it becomes HTML of the tooltip.

```slim
= tag.span week.hours, data: tooltip_html_data(render('week', week:), css_class: 'week-tooltip', follow: true)
```

Such an element has no `title` and does not sit inside an element with one, Redmine 7.1 would show the tooltip of the title as well. An element with a `title` inside it shows the tooltip of its title instead, e.g. an icon in a calendar entry. Elements without a `title` attribute work, e.g. the shapes of an SVG. The tooltip closes when the element leaves the page, on scroll and with Escape.

A text shortened by CSS gets its whole text as tooltip with `data-cut-title`, only while it is cut: a text shown in full needs none. The attribute belongs to the element that hides the overflow (`overflow: hidden`, e.g. with `-webkit-line-clamp`), a link inside it gets no `title`. Nothing with a tooltip of its own may sit inside that element, e.g. an edit button: a tooltip stays while the pointer is inside its element, so the button would show the text instead of its own tooltip. Put such a button beside the text.

```slim
.subject
  span.title-text data-cut-title=true = link_to issue.subject, issue_path(issue)
  button.edit-title type='button' title=l(:button_edit)
```

`AdditionalsTooltip.flash(element, text, duration)` shows a text at once, e.g. the confirmation of a click, and hides it after `duration` milliseconds (default 2000). An optional fourth argument, the `DOMRect` of the element, places the text when the element is hidden meanwhile, e.g. an entry of the context menu. `AdditionalsTooltip.release(element)` closes the tooltip of an element before its `title` changes, otherwise closing the tooltip later gives back the former title.

## Sorting

The Stimulus controller `additionals-sortable` lets the user reorder the children of an element by dragging their handle, e.g. the rows of a `tbody`. Escape puts a dragged element back.

| Value | Default | Meaning |
| --- | --- | --- |
| `handle` | `.sort-handle` | the part of an element to drag it by |
| `items` | all children | selector of the elements that can be dragged |
| `group` | none | lists with the same group exchange their elements |

When the order changed, the list that received the element dispatches `additionals-sortable:update` with `detail.item` and `detail.from` (the list the element came from). Saving the order is up to the plugin:

```slim
tbody data-controller='additionals-sortable' data-action='additionals-sortable:update->my-lines#renumber'
  - lines.each do |line|
    tr
      td = sprite_icon 'reorder', '', css_class: 'sort-handle'
      td = line.name
```

While dragging, the element floats above the page with the class `additionals-sortable-item-dragging`, `html` has the class `additionals-sortable-dragging`, and a placeholder of the class `additionals-sortable-placeholder` shows where the element lands. The element itself moves only on drop, so controllers inside it (e.g. a chart) connect again only once.
