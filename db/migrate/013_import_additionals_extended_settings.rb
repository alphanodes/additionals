# frozen_string_literal: true

# The settings of additionals are extended settings now: takes over the values
# of the plugin settings of Redmine that differ from their default
class ImportAdditionalsExtendedSettings < ActiveRecord::Migration[7.2]
  def up
    AdditionalsSetting.import_plugin_settings 'additionals'
  end

  def down
    # The plugin settings of Redmine stay in place, nothing to restore
  end
end
