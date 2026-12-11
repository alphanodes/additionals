# frozen_string_literal: true

# The settings of plugins with tiles are extended settings now: takes over the
# values of their plugin settings of Redmine that differ from their default.
# Of additionals and of the plugins Redmine migrates before it (sorted by id,
# e.g. additional_tags): their own takeover found no table yet. Any later
# plugin takes over in its own migration, after its older migrations changed
# its plugin settings of Redmine (taken over here, such a change would be lost).
class ImportAdditionalsExtendedSettings < ActiveRecord::Migration[7.2]
  def up
    SettingsTiles.plugins.select { |plugin| plugin <= 'additionals' }
                 .each { |plugin| AdditionalsSetting.import_plugin_settings plugin }
  end

  def down
    # The plugin settings of Redmine stay in place, nothing to restore
  end
end
