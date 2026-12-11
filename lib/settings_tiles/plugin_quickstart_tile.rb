# frozen_string_literal: true

module SettingsTiles
  # The quick start of a plugin ("Quick start for HRM"). A plugin names its partial.
  class PluginQuickstartTile < Base
    key :quickstart
    label :label_settings_tile_quickstart, with_plugin_name: true
    topic :help
    icon 'help'

    # Only while the quick start is active (setting activate_quickstart of the plugin)
    def self.available?
      plugin.camelize.constantize.setting? :activate_quickstart
    end

    abstract!
  end
end
