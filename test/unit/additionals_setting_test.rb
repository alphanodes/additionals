# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class AdditionalsSettingTest < Additionals::TestCase
  TILES = SettingsTiles

  class ReadingJob < ApplicationJob
    def perform
      AdditionalsSetting.values('additionals')[:on]
    end
  end

  def setup
    prepare_tests
    TILES.register 'additionals', :test_tile, label: :label_wiki, topic: :issues, partial: 'additionals/settings/wiki',
                                              settings: { on: { type: :boolean }, token: { type: :string, secret: true } }
  end

  def teardown
    TILES.unregister 'additionals', :test_tile
  end

  def test_value_is_the_stored_one_else_the_default_of_the_declaration
    TILES.register 'additionals', :test_defaults, label: :label_wiki, topic: :issues, partial: 'x',
                                                  settings: { count: { type: :integer, default: 10 } }
    AdditionalsSetting.write 'additionals', { on: true }

    assert_equal [true, false, 10], [AdditionalsSetting.value('additionals', :on), AdditionalsSetting.value('additionals', :token).present?,
                                     AdditionalsSetting.value('additionals', :count)]
  ensure
    TILES.unregister 'additionals', :test_defaults
  end

  # A value no tile declares is an internal value of the plugin, stored and
  # read the same way, without default
  def test_plugin_reads_declared_settings_and_internal_values
    AdditionalsSetting.write 'additionals', { on: true }

    with_plugin_settings 'additionals', test_internal: 'internal value' do
      assert Additionals.setting(:on)
      assert Additionals.setting?(:on)
      assert_equal 'internal value', Additionals.setting(:test_internal)
    end

    assert_nil Additionals.setting(:test_internal)
  end

  # redmine_plugin_kit writes and reads settings of a plugin this way
  # (rake redmine_plugin_kit:setting_set / setting_get)
  def test_write_setting_types_declared_settings_and_keeps_internal_values
    Additionals.write_setting 'on', '1'
    Additionals.write_setting 'test_internal', 'TESTING'

    assert_equal({ on: true, test_internal: 'TESTING' }, AdditionalsSetting.values('additionals'))
    assert_equal [true, 'TESTING'], [Additionals.read_setting('on'), Additionals.read_setting('test_internal')]
  end

  def test_write_setting_rejects_a_value_out_of_its_values
    TILES.register 'additionals', :test_enum, label: :label_wiki, topic: :issues, partial: 'x',
                                              settings: { menu: { type: :enum, values: %w[top app] } }

    assert_raises(ArgumentError) { Additionals.write_setting 'menu', 'side' }
  ensure
    TILES.unregister 'additionals', :test_enum
  end

  def test_import_takes_values_differing_from_their_default_once
    TILES.register 'additionals', :test_defaults, label: :label_wiki, topic: :issues, partial: 'x',
                                                  settings: { count: { type: :integer, default: 10 } }

    AdditionalsSetting.write 'additionals', { token: 'kept' }
    with_legacy_plugin_settings on: '1', count: '10', token: 'abc' do
      AdditionalsSetting.import_plugin_settings 'additionals'
    end

    assert_equal({ token: 'kept', on: true }, AdditionalsSetting.values('additionals'))
  ensure
    TILES.unregister 'additionals', :test_defaults
  end

  def test_import_takes_structures_and_blank_values_of_an_enum
    TILES.register 'additionals', :test_structures, label: :label_wiki, topic: :issues, partial: 'x',
                                                    settings: { columns: { type: :hash, default: { column_names: %w[subject] } },
                                                                ids: { type: :list },
                                                                menu: { type: :enum, values: ['', 'top'], default: 'top' } }
    legacy = ActiveSupport::HashWithIndifferentAccess.new(columns: { column_names: ['', 'subject', 'status'] },
                                                          ids: ['', '3'], menu: '')

    with_legacy_plugin_settings legacy do
      AdditionalsSetting.import_plugin_settings 'additionals'
    end

    assert_equal({ columns: { 'column_names' => %w[subject status] }, ids: %w[3], menu: '' },
                 AdditionalsSetting.values('additionals'))
  ensure
    TILES.unregister 'additionals', :test_structures
  end

  def test_import_without_plugin_settings
    Setting.where(name: 'plugin_additionals').delete_all

    assert_nothing_raised { AdditionalsSetting.import_plugin_settings 'additionals' }
    assert_empty AdditionalsSetting.values('additionals')
  end

  # A text cleared on purpose stays blank, a number left empty takes its
  # default unless blank is declared a value of its own
  def test_import_takes_blank_texts_and_declared_blank_values
    TILES.register 'additionals', :test_blank, label: :label_wiki, topic: :issues, partial: 'x',
                                               settings: { name: { type: :string, default: 'Company' },
                                                           limit: { type: :integer, default: 10, blank: true },
                                                           count: { type: :integer, default: 5 } }

    with_legacy_plugin_settings name: '', limit: '', count: '' do
      AdditionalsSetting.import_plugin_settings 'additionals'
    end

    assert_equal({ name: '', limit: '' }, AdditionalsSetting.values('additionals'))
    assert_equal(['', '', 5], %i[name limit count].map { |name| AdditionalsSetting.value 'additionals', name })
  ensure
    TILES.unregister 'additionals', :test_blank
  end

  # Values no tile declares are taken over only if the plugin names them
  def test_import_takes_named_internal_values
    with_legacy_plugin_settings last_run: '2026-12-10', other: 'x' do
      AdditionalsSetting.import_plugin_settings 'additionals', internal: %i[last_run]
    end

    assert_equal({ last_run: '2026-12-10' }, AdditionalsSetting.values('additionals'))
  end

  # Before the migration of additionals: settings read while booting (e.g.
  # the disabled modules) are their defaults, without a query
  def test_values_before_the_table_exists
    RedminePluginKit::Loader.stubs(:redmine_database_ready?).returns false

    assert_equal 0, count_sql_queries(matching: /additionals_settings/) { AdditionalsSetting.values 'additionals' }
    assert_equal [], Additionals.setting(:disabled_modules)
  end

  def test_with_values_changes_and_restores_declared_settings_and_internal_values
    AdditionalsSetting.write 'additionals', { on: true }

    AdditionalsSetting.with_values 'additionals', on: '0', test_internal: 'during' do
      assert_not Additionals.setting?(:on)
      assert_equal 'during', Additionals.setting(:test_internal)
    end

    assert Additionals.setting?(:on)
    assert_nil Additionals.setting(:test_internal)
  end

  def test_values_keep_their_types
    { 'on' => true, 'off' => false, 'count' => 5, 'ids' => [1, 3], 'name' => 'text' }.each do |name, value|
      AdditionalsSetting.create!(plugin: 'additionals', name:, value:)

      assert_equal value, AdditionalsSetting.find_by(plugin: 'additionals', name:).value, name
    end
  end

  def test_value_nil_stays_nil
    AdditionalsSetting.create! plugin: 'additionals', name: 'reset', value: nil

    assert_nil AdditionalsSetting.find_by(plugin: 'additionals', name: 'reset').value
  end

  def test_name_is_unique_per_plugin
    AdditionalsSetting.create! plugin: 'additionals', name: 'on', value: true

    assert_not AdditionalsSetting.new(plugin: 'additionals', name: 'on').valid?
    assert_predicate AdditionalsSetting.new(plugin: 'other', name: 'on'), :valid?
  end

  def test_row_is_never_deleted
    setting = AdditionalsSetting.create! plugin: 'additionals', name: 'on', value: true

    assert_no_difference 'AdditionalsSetting.count' do
      setting.destroy
    end
  end

  def test_write_stores_only_the_given_settings
    AdditionalsSetting.write 'additionals', { on: true, count: 5 }, user: users(:users_001)
    AdditionalsSetting.write 'additionals', { on: false }, user: users(:users_002)

    assert_equal({ on: false, count: 5 }, AdditionalsSetting.values('additionals'))
    assert_equal({ 'count' => 1, 'on' => 2 }, AdditionalsSetting.where(plugin: 'additionals').pluck(:name, :user_id).to_h)
  end

  def test_write_nil_resets_to_the_default_and_keeps_the_row
    AdditionalsSetting.write 'additionals', { on: true }

    assert_no_difference 'AdditionalsSetting.count' do
      AdditionalsSetting.write 'additionals', { on: nil }
    end
    assert_equal({ on: nil }, AdditionalsSetting.values('additionals'))
  end

  def test_secret_is_encrypted_in_the_database
    Redmine::Configuration.with 'database_cipher_key' => 'secret' do
      AdditionalsSetting.write 'additionals', { token: 'abc' }

      assert_match(/\Aaes-256-cbc:/, AdditionalsSetting.find_by(plugin: 'additionals', name: 'token').value)
      assert_equal 'abc', AdditionalsSetting.values('additionals')[:token]
    end
  end

  def test_secret_that_cannot_be_decrypted_counts_as_reset
    Redmine::Configuration.with 'database_cipher_key' => 'secret' do
      AdditionalsSetting.write 'additionals', { token: 'abc', on: true }
    end

    Redmine::Configuration.with 'database_cipher_key' => 'other' do
      assert_equal({ token: nil, on: true }, AdditionalsSetting.values('additionals'))
    end
  end

  # Another cipher key does not always raise: about one time in 300 the padding
  # fits by chance and random bytes come out, stored here on purpose
  def test_secret_decrypted_to_random_bytes_counts_as_reset
    Redmine::Configuration.with 'database_cipher_key' => 'secret' do
      AdditionalsSetting.write 'additionals', { token: "\xB3I\a\x1D!\xD0\xD7N".b, on: true }

      assert_equal({ token: nil, on: true }, AdditionalsSetting.values('additionals'))
    end
  end

  def test_secret_with_umlauts_is_read_as_written
    Redmine::Configuration.with 'database_cipher_key' => 'secret' do
      AdditionalsSetting.write 'additionals', { token: 'Schlüssel' }

      assert_equal 'Schlüssel', AdditionalsSetting.values('additionals')[:token]
    end
  end

  def test_values_are_read_once
    AdditionalsSetting.write 'additionals', { on: true }
    AdditionalsSetting.values 'additionals'

    assert_equal(0, count_sql_queries { AdditionalsSetting.values 'additionals' })
  end

  def test_change_in_another_process_is_read_after_the_check_of_redmine
    AdditionalsSetting.write 'additionals', { on: true }
    AdditionalsSetting.values 'additionals'
    change_in_another_process on: false

    assert AdditionalsSetting.values('additionals')[:on]

    Setting.check_cache

    assert_not AdditionalsSetting.values('additionals')[:on]
  end

  # The next full second, also when the marker is stored for the first time:
  # MySQL cuts the fraction, an earlier time could miss another process
  def test_write_marks_the_change_for_other_processes_at_the_next_second
    [true, false].each do |stored|
      Setting.where(name: AdditionalsSetting::MARKER_SETTING).delete_all
      Setting.insert({ name: AdditionalsSetting::MARKER_SETTING, value: '', updated_on: 1.day.ago }) if stored

      travel_to Time.zone.local(2026, 12, 10, 12, 0, 0.4r), with_usec: true do
        AdditionalsSetting.write 'additionals', { on: stored }
      end

      assert_equal Time.zone.local(2026, 12, 10, 12, 0, 1), Setting.where(name: AdditionalsSetting::MARKER_SETTING).pick(:updated_on),
                   "stored before: #{stored}"
    end
  end

  # Older versions of Redmine stored the parameters of the form as they were
  def test_legacy_plugin_settings_stored_as_parameters
    Setting.where(name: 'plugin_additionals').delete_all
    parameters = ActionController::Parameters.new 'on' => '1'
    Setting.insert({ name: 'plugin_additionals', value: parameters.to_yaml, updated_on: Time.current })

    assert_equal({ on: '1' }, AdditionalsSetting.legacy_plugin_settings('additionals'))
  end

  def test_write_without_values_marks_no_change
    Setting.where(name: AdditionalsSetting::MARKER_SETTING).delete_all

    AdditionalsSetting.write 'additionals', {}

    assert_not Setting.exists?(name: AdditionalsSetting::MARKER_SETTING)
  end

  # Values read within a transaction rolled back were never stored, and no
  # other process learns of a change
  def test_write_rolled_back_leaves_neither_values_nor_a_change
    Setting.where(name: AdditionalsSetting::MARKER_SETTING).delete_all

    AdditionalsSetting.transaction do
      AdditionalsSetting.write 'additionals', { on: true }

      assert AdditionalsSetting.value('additionals', :on)
      raise ActiveRecord::Rollback
    end

    assert_not AdditionalsSetting.value('additionals', :on)
    assert_not Setting.exists?(name: AdditionalsSetting::MARKER_SETTING)
  end

  # A default reads like a stored value, a hash with string keys
  def test_default_of_a_hash_has_string_keys
    TILES.register 'additionals', :test_defaults, label: :label_wiki, topic: :issues, partial: 'x',
                                                  settings: { columns: { type: :hash, default: { column_names: %w[a] } } }

    assert_equal({ 'column_names' => %w[a] }, AdditionalsSetting.value('additionals', :columns))
  ensure
    TILES.unregister 'additionals', :test_defaults
  end

  def test_job_reads_a_change_made_since_its_worker_started
    AdditionalsSetting.write 'additionals', { on: true }
    AdditionalsSetting.values 'additionals'
    change_in_another_process on: false

    assert_not ReadingJob.perform_now
  end

  private

  # The plugin settings of Redmine as before the change to extended settings,
  # stored in their row: the plugin no longer registers them with Redmine
  def with_legacy_plugin_settings(values)
    Setting.where(name: 'plugin_additionals').delete_all
    Setting.insert({ name: 'plugin_additionals', value: values.to_h.to_yaml, updated_on: Time.current })
    yield
  end

  # Changes a value as another process would: its cache is cleared there, here
  # only the time of change in the settings of Redmine tells
  def change_in_another_process(values)
    values.each do |name, value|
      AdditionalsSetting.where(plugin: 'additionals', name: name.to_s).update_all value:
    end
    Setting.where(name: AdditionalsSetting::MARKER_SETTING).update_all updated_on: 1.minute.from_now
  end
end
