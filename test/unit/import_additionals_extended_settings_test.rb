# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__
require File.expand_path '../../../db/migrate/013_import_additionals_extended_settings', __FILE__

class ImportAdditionalsExtendedSettingsTest < Additionals::TestCase
  PLUGINS = %w[additional_test additionals redmine_test].freeze

  def setup
    prepare_tests
    PLUGINS.each do |plugin|
      SettingsTiles.register plugin, :test_tile, label: :label_wiki, topic: :issues, partial: 'x',
                                                 settings: { on: { type: :boolean } }
      Setting.where(name: "plugin_#{plugin}").delete_all
      Setting.insert({ name: "plugin_#{plugin}", value: { 'on' => '1' }.to_yaml, updated_on: Time.current })
    end
  end

  def teardown
    PLUGINS.each { |plugin| SettingsTiles.unregister plugin, :test_tile }
  end

  # Redmine migrates plugins sorted by id: a later plugin takes over in its own
  # migration, after its older migrations changed its plugin settings
  def test_takes_over_additionals_and_the_plugins_migrated_before
    ImportAdditionalsExtendedSettings.new.up

    assert_equal([true, true, nil], PLUGINS.map { |plugin| AdditionalsSetting.values(plugin)[:on] })
  end
end
