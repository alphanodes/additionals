# frozen_string_literal: true

module Additionals
  module Patches
    module FormattingHelperPatch
      extend ActiveSupport::Concern

      included do
        prepend InstanceOverwriteMethods
      end

      module InstanceOverwriteMethods
        def heads_for_wiki_formatter
          super
          return if @additionals_macro_list

          @additionals_macro_list = AdditionalsMacro.macros filtered: Additionals.setting(:hidden_macros_in_toolbar).to_a,
                                                            only_names: true,
                                                            controller_only: controller_name

          return if @additionals_macro_list.none?

          # the menu of the button is one of the select fields
          content_for :header_tags do
            safe_join [additionals_library_load(:select_fields),
                       javascript_include_tag('additionals_macro_button', plugin: 'additionals'),
                       javascript_tag("additionalsMacroButton(#{@additionals_macro_list.to_json});")]
          end
        end
      end
    end
  end
end
