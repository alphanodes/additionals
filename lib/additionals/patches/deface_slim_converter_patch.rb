# frozen_string_literal: true

module Additionals
  module Patches
    # Deface turns a Slim template into ERB before it applies overrides. Slim's ERB
    # converter writes its own escaping into that ERB (escape_html_safe for =), meant
    # for ERB that outputs as is. Rails escapes <%= %> itself, so text was escaped twice
    # and a translation like L'albero showed as L&#39;albero
    # (https://github.com/spree/deface/issues/173). Without the escaping of Slim, Rails
    # escapes once, and html_safe strings stay as they are. Static text of the template
    # (literal attribute values, = 'literal') is no longer escaped either, so a Slim view
    # used by Deface must not put " in a literal attribute value or < in a literal output.
    module DefaceSlimConverterPatch
      private

      def rails_converter
        slim_erb_converter.new Temple::OptionMap.new(Slim::RailsTemplate.options.to_h.except(:engine).merge(disable_escape: true))
      end
    end
  end
end
