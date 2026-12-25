# frozen_string_literal: true

module Additionals
  module Patches
    # The macro button of Redmine 7.1 (https://www.redmine.org/issues/30986) lists
    # every macro there is. This limits it to those AdditionalsMacro offers on the
    # page: usable there, allowed for the user and not hidden in the settings.
    # FormattingHelperPatch collects them before the toolbar is rendered.
    module WikiToolbarPatch
      extend ActiveSupport::Concern

      included do
        singleton_class.prepend ClassOverwriteMethods
      end

      module ClassOverwriteMethods
        def macros
          names = AdditionalsMacro::Current.toolbar_names
          return super if names.nil?

          super.select { |macro| names.include? macro[:name] }
        end

        # Without macros there is nothing to choose from
        def buttons(format)
          groups = super
          return groups if groups.nil? || AdditionalsMacro::Current.toolbar_names != []

          groups.map { |names| names - ['macro'] }
        end
      end
    end
  end
end
