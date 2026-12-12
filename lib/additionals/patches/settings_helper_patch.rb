# frozen_string_literal: true

module Additionals
  module Patches
    module SettingsHelperPatch
      extend ActiveSupport::Concern

      included do
        prepend InstanceOverwriteMethods
      end

      module InstanceOverwriteMethods
        # A tab of the settings of Redmine with a tile leads the search of the
        # extended settings to its fields, one that tiles complement shows
        # them below its form: its partial is rendered within one of
        # additionals, unchanged (overrides of it apply). A tab without a
        # partial or one wrapped already (tabs another plugin keeps) stays.
        def administration_settings_tabs
          super.each do |tab|
            next if tab[:partial].nil? || tab[:redmine_partial]
            next if !SettingsTiles::REDMINE_TAB_TOPICS.key?(tab[:name].to_sym) && SettingsTiles.complementing(tab[:name]).empty?

            tab[:redmine_partial] = tab[:partial]
            tab[:partial] = 'additionals/settings_tab_with_tiles'
          end
        end
      end
    end
  end
end
