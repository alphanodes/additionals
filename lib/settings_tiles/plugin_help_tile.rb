# frozen_string_literal: true

module SettingsTiles
  # The help of a plugin ("Help for Passwords"): the access to its online help.
  # A plugin names its partial.
  class PluginHelpTile < Base
    key :help
    label :label_settings_tile_help, with_plugin_name: true
    topic :help
    icon 'help'

    setting :docs_access_token, type: :string

    abstract!
  end
end
