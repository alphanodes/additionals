# frozen_string_literal: true

module AdditionalsClipboardHelper
  # Creates a button that copies text to clipboard
  #
  # @param text [String] The text to copy to clipboard
  # @param url [String] Loads the text with a POST request on click instead ({ text: '...' }
  #   as JSON), for values that must not be part of the page
  # @param error_label [String] Tooltip text if loading from url fails
  # @param icon [String] Custom icon name (default: 'copy')
  # @param css_class [String] Additional CSS classes
  # @param title [String] Tooltip text (default: l(:button_copy))
  # @return [String] HTML button element
  def clipboard_copy_button(text = nil, url: nil, error_label: nil, icon: 'copy', css_class: nil, title: nil)
    return if text.blank? && url.blank?

    css_classes = ['clipboard-copy-button', css_class].compact.join ' '
    title ||= l :button_copy

    tag.a sprite_icon(icon),
          href: '#',
          class: css_classes,
          title:,
          data: clipboard_copy_data(text, url:, error_label:)
  end

  # Data attributes that make an element copy a text, or the text of url, on click
  # (see clipboard_copy_button)
  def clipboard_copy_data(text = nil, url: nil, error_label: nil)
    { controller: 'clipboard-feedback',
      action: 'click->clipboard-feedback#copy',
      'clipboard-feedback-text-value': (text if url.blank?),
      'clipboard-feedback-url-value': url,
      'clipboard-feedback-error-label-value': error_label }.compact
  end

  # Renders text with clipboard functionality
  #
  # @param text [String] The text to display and make copyable
  # @param with_button [Boolean] If true, shows text + button. If false, text is clickable (default: true)
  # @param icon [String] Custom icon name for button (default: 'copy')
  # @param css_class [String] Additional CSS classes
  # @param title [String] Tooltip text (default: l(:button_copy))
  # @return [String] HTML element with clipboard functionality
  def render_text_with_clipboard(text, with_button: true, icon: 'copy', css_class: nil, title: nil)
    return if text.blank?

    title ||= l :button_copy

    if with_button
      safe_join [tag.span(text, class: 'clipboard-text'),
                 clipboard_copy_button(text, icon:, css_class:, title:)], ' '
    else
      css_classes = ['clipboard-text', css_class].compact.join ' '
      tag.abbr text,
               class: css_classes,
               title:,
               data: { controller: 'clipboard-feedback',
                       action: 'click->clipboard-feedback#copy',
                       'clipboard-feedback-text-value': text,
                       'clipboard-feedback-copied-label-value': l(:label_copied_to_clipboard),
                       'clipboard-feedback-original-title-value': title }
    end
  end
end
