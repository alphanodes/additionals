# frozen_string_literal: true

module Additionals
  # A plugin whose settings are extended settings (tiles of the page of
  # extended settings) reads them from AdditionalsSetting: typed, with the
  # default of their declaration, without a query. Extended after
  # RedminePluginKit::PluginBase, it replaces setting and setting?:
  #
  #   include RedminePluginKit::PluginBase
  #   extend Additionals::ExtendedSettings
  #
  # A setting no tile declares (e.g. a mark set by a migration) is read from
  # the plugin settings of Redmine as before.
  module ExtendedSettings
    def setting(name)
      return super unless Additionals::SettingsTiles.definitions(plugin_id).key? name.to_sym

      AdditionalsSetting.value plugin_id, name
    end

    def setting?(name)
      RedminePluginKit.true? setting(name)
    end

    # Whether the plugin with this id reads extended settings
    def self.used_by?(plugin_id)
      plugin_module = plugin_id.to_s.camelize.safe_constantize
      plugin_module.is_a?(Module) && plugin_module.singleton_class.include?(self)
    end
  end
end
