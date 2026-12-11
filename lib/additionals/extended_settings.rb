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
  # A value no tile declares (e.g. a mark set by a migration, the time of a
  # run) is an internal value: the plugin writes it with write_setting, it is
  # read the same way, without default. The plugin registers no plugin
  # settings with Redmine.
  module ExtendedSettings
    def setting(name)
      AdditionalsSetting.value plugin_id, name
    end

    def setting?(name)
      RedminePluginKit.true? setting(name)
    end

    # Writes a setting, a declared one typed as its tile declares it, else as
    # internal value. redmine_plugin_kit writes plugin settings this way, e.g.
    # rake redmine_plugin_kit:setting_set name=<plugin> setting=... value=...
    def write_setting(name, value)
      name = name.to_sym
      definitions = SettingsTiles.definitions plugin_id
      if definitions.key? name
        schema = Additionals::SettingsSchema.new definitions.slice(name), { name => value }
        raise ArgumentError, schema.full_messages.join(', ') unless schema.valid?

        value = schema.typed_settings[name]
      end
      AdditionalsSetting.write plugin_id, { name => value }, user: nil
    end

    # Reads a setting for redmine_plugin_kit (rake redmine_plugin_kit:setting_get)
    def read_setting(name)
      setting name
    end

    # Whether the plugin with this id reads extended settings
    def self.used_by?(plugin_id)
      plugin_module = plugin_id.to_s.camelize.safe_constantize
      plugin_module.is_a?(Module) && plugin_module.singleton_class.include?(self)
    end
  end
end
