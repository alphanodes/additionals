# frozen_string_literal: true

module Additionals
  module Patches
    module FormattingHelperPatch
      extend ActiveSupport::Concern

      included do
        prepend InstanceOverwriteMethods
      end

      module InstanceOverwriteMethods
        # Every view has it as a global helper, but core also extends other objects with
        # the helper of the text formatter, e.g. its helper tests
        include AdditionalsAssetLoaderHelper

        def heads_for_wiki_formatter
          super
          return if @additionals_macro_list

          @additionals_macro_list = AdditionalsMacro.toolbar_names controller_only: controller_name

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
