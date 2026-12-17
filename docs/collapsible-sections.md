# Collapsible Sections

A list whose entries open their details uses the class `additionals-collapsible` on a `<details>`. The browser opens and closes it, also with the keyboard, so it needs no JavaScript. The styles are part of `additionals.css`, which is loaded on every page. The name stands in a grey bar, the content below it, both in one frame. In a `.box` the section has no frame of its own, the box is the frame. A page needs no styles of its own for it.

```slim
details.additionals-collapsible
  summary
    span.collapsible-title
      = svg_icon_tag 'users'
      = group.name
    span.collapsible-info
      span title=l(:label_user_plural)
        = svg_icon_tag 'users'
        = number_with_delimiter group.users.size
  div
    = render 'members', group:
```

| Part | Meaning |
| --- | --- |
| `.collapsible-title` | the name of the section, with an icon in front and links such as an edit button behind it |
| `.collapsible-info` | optional, at the right edge: a `<span>` for each number, with an icon in front and a title that explains it |
| one element after the `summary` | the content |

The section has exactly one element with the content, as each one gets a padding of its own. Set `open=true` for a section that starts open. A script opens it with `element.open = true`, the event `toggle` tells when the user did.

Content that takes long to load can wait until the section opens: `render_async` with `lazy: true` sends its request once the placeholder becomes visible.

```slim
details.additionals-collapsible
  summary
    span.collapsible-title = group.name
  = render_async members_path(group), lazy: true, min_height: 40 do
    = l :label_loading
```
