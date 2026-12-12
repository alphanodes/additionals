# frozen_string_literal: true

module Additionals
  module Patches
    module SettingsHelperPatch
      extend ActiveSupport::Concern

      included do
        prepend InstanceOverwriteMethods
      end

      module InstanceOverwriteMethods
        # A tab of the settings of Redmine that tiles of the extended settings
        # complement shows them below its form: its partial is rendered
        # within one of additionals, unchanged (overrides of it apply)
        def administration_settings_tabs
          super.each do |tab|
            next if SettingsTiles.complementing(tab[:name]).empty?

            tab[:redmine_partial] = tab[:partial]
            tab[:partial] = 'additionals/settings_tab_with_tiles'
          end
        end
      end
    end
  end
end
