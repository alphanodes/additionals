# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class RedmineSettingNamesTest < Additionals::TestCase
  NAMES = Additionals::RedmineSettingNames

  def setup
    prepare_tests
  end

  # Every tab with a tile has settings to find: a tab whose partial Redmine
  # rebuilt shows here instead of as a search finding nothing
  def test_every_tab_with_a_tile_has_named_settings
    tabs = SettingsTiles.all.select { |tile| tile.plugin.nil? }

    assert_equal SettingsTiles::REDMINE_TAB_TOPICS.keys.to_set, tabs.to_set(&:tab)
    tabs.each { |tile| assert_not_empty NAMES.names(tile.tab_partial), "no settings on tab #{tile.tab}" }
  end

  # A field is named as Redmine labels it: setting_<name>, or its label: as
  # locale key; a legend naming a setting names it too. Without a name of
  # its own (label: false), unless a label stands right before it, or with a
  # name built at runtime, or a locale key without a setting is not found.
  def test_names_as_redmine_labels_the_fields
    display = NAMES.names 'settings/display'
    issues = NAMES.names 'settings/issues'
    mail_handler = NAMES.names 'settings/mail_handler'

    assert_equal %i[setting_date_format label_theme], display.values_at(:date_format, :ui_theme)
    assert_equal :setting_issue_list_default_columns, issues[:issue_list_default_columns]
    assert_equal :label_default_query, issues[:default_issue_query]
    assert_not_includes issues.keys, :parent_issue_dates
    assert_not_includes mail_handler.keys, :mail_handler_enable_regex_delimiters
    assert_not_includes mail_handler.keys, :mail_handler_enable_regex
    assert_empty NAMES.names('settings/unknown')
  end

  def test_search_entries_in_the_language_of_the_user
    I18n.with_locale :de do
      entries = NAMES.search_entries 'settings/authentication'

      assert_includes entries, { key: :session_lifetime, label: I18n.t(:setting_session_lifetime) }
      assert_equal entries.size, entries.uniq { |entry| entry[:label] }.size
    end
  end
end
