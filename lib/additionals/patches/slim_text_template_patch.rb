# frozen_string_literal: true

module Additionals
  module Patches
    # Rails does not escape HTML in ERB templates of plain text, e.g. the text part of a
    # mail (ActionView::Template::Handlers::ERB.escape_ignore_list). Slim escaped there too,
    # so a name like Tom & Jerry showed as Tom &amp; Jerry. The same list applies to Slim now.
    module SlimTextTemplatePatch
      def call(template, source = nil)
        return super unless ActionView::Template::Handlers::ERB.escape_ignore_list.include? template.type

        self.class.compile (source || template.source),
                           self.class.options.to_h.merge(file: template.identifier, disable_escape: true)
      end
    end
  end
end
