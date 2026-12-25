# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class SettingsTilesTest < Additionals::TestCase
  TILES = SettingsTiles

  def setup
    prepare_tests
  end

  def teardown
    %i[wiki macros help].each { |key| TILES.unregister 'test_plugin', key }
  end

  def test_registered_tile_is_found
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'additionals/settings/wiki',
                                         settings: { 'open_external_urls' => { type: :boolean } }
    tile = TILES.find 'test_plugin', 'wiki'

    assert_equal ['test_plugin', :wiki, 'additionals/settings/wiki'], [tile.plugin, tile.key, tile.partial]
    assert_equal({ open_external_urls: { type: :boolean } }, tile.settings)
  end

  # Every tab of the settings of Redmine is a tile in its topic, before the
  # tiles of plugins
  def test_tabs_of_redmine_are_tiles_first_in_their_topic
    tiles = TILES.all.select { |tile| tile.topic == :projects }

    assert_equal [nil, :redmine_projects, { controller: '/settings', action: 'index', tab: :projects }],
                 [tiles.first.plugin, tiles.first.key, tiles.first.url]
    # A tab another plugin adds has no topic, no tile
    tabs = SettingsController.helpers.administration_settings_tabs.to_set { |tab| tab[:name].to_sym }

    assert_equal tabs & TILES::REDMINE_TAB_TOPICS.keys, TILES.all.to_set { |tile| tile.tab if tile.plugin.nil? }.delete(nil)
  end

  # Tiles that complement the same tab of Redmine belong together, also
  # across topics; the tab first, the tile itself left out
  def test_related_tiles_share_their_tab_of_redmine
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :wiki, url: '/admin/info', redmine_settings: :projects
    TILES.register 'test_plugin', :help, label: :label_help, topic: :help, url: '/admin/info'
    wiki = TILES.find 'test_plugin', :wiki
    related = TILES.related(wiki).map { |tile| [tile.plugin, tile.key] }

    assert_equal [nil, :redmine_projects], related.first
    assert_includes related, ['additionals', :disabled_modules]
    assert_not_includes related, ['test_plugin', :wiki]
    assert_empty TILES.related(TILES.find('test_plugin', :help))
    assert_includes TILES.complementing(:projects), wiki
    assert(TILES.complementing(:projects).all?(&:plugin))
  end

  # A setting is named as its form shows it: the declared label, or by
  # convention label_<setting>; the search finds each name once and no
  # setting that does not exist in the context (if:)
  def test_names_of_the_settings
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'x',
                                         settings: { issue_status_x: { type: :list, label: :label_issue_status_change },
                                                     issue_status_y: { type: :string, label: :label_issue_status_change },
                                                     new_ticket_message: { type: :text },
                                                     service_url: { type: :string, label: 'URL' },
                                                     internal_marker: { type: :string },
                                                     hidden_url: { type: :string, label: 'Hidden', if: ->(_schema) { false } } }
    tile = TILES.find 'test_plugin', :wiki

    labels = %i[issue_status_x new_ticket_message service_url internal_marker].map { |key| tile.setting_label key }

    assert_equal [I18n.t(:label_issue_status_change), I18n.t(:label_new_ticket_message), 'URL', nil], labels
    assert_equal [{ key: :issue_status_x, label: I18n.t(:label_issue_status_change) },
                  { key: :new_ticket_message, label: I18n.t(:label_new_ticket_message) },
                  { key: :service_url, label: 'URL' }], tile.search_entries
    assert_equal :label_new_ticket_message, tile.labeled_settings.dig(:new_ticket_message, :label)
  end

  # Found without being shown: the plugin, the topic and the declared terms,
  # translated; a tab of Redmine has no plugin
  def test_search_terms
    TILES.register 'additionals', :wiki_terms, label: :label_wiki, topic: :issues, url: '/admin/info',
                                               search_terms: [:label_roadmap, 'Kanban', :label_issue_plural]
    tile = TILES.find 'additionals', :wiki_terms
    redmine_tab = TILES.all.detect { |candidate| candidate.key == :redmine_projects }

    I18n.with_locale :de do
      assert_equal %w[Additionals Tickets Roadmap Kanban], TILES.search_terms(tile)
      assert_equal %w[Projekte], TILES.search_terms(redmine_tab)
    end
  ensure
    TILES.unregister 'additionals', :wiki_terms
  end

  def test_search_terms_are_added_to_those_of_the_superclass
    base = Class.new(SettingsTiles::Base) { search_terms 'CRM' }
    tile = Class.new(base) { search_terms :label_roadmap }

    assert_equal [['CRM', :label_roadmap], ['CRM'], []], [tile.search_terms, base.search_terms, SettingsTiles::Base.search_terms]
  end

  def test_list_defaults_with_the_names_of_their_partial
    tile = Class.new SettingsTiles::Base do
      plugin 'test_plugin'
      key :list
      list_defaults :test_entry, columns: %w[name updated_on]
      list_defaults :other_entry, columns: %w[name], totals: false
    end

    assert_equal({ test_entry_list_defaults: { type: :hash, label: :additionals_query_list_defaults,
                                               default: { column_names: %w[name updated_on] } },
                   test_entry_list_default_totals: { type: :list, label: :additionals_query_list_default_totals },
                   other_entry_list_defaults: { type: :hash, label: :additionals_query_list_defaults,
                                                default: { column_names: %w[name] } } },
                 tile.settings)
  end

  # A tile shows whether its settings are all on their defaults: a reset
  # value is stored as nil, a tile without settings has no defaults
  def test_tile_on_its_defaults
    wiki = TILES.find 'additionals', :wiki
    TILES.register 'test_plugin', :help, label: :label_help, topic: :help, url: '/admin/info'

    assert_predicate wiki, :on_defaults?
    assert_not_predicate TILES.find('test_plugin', :help), :on_defaults?

    AdditionalsSetting.write 'additionals', { global_wiki_sidebar: 'own' }

    assert_not_predicate wiki, :on_defaults?

    AdditionalsSetting.write 'additionals', { global_wiki_sidebar: nil }

    assert_predicate wiki, :on_defaults?
  end

  # Records the tile manages count like values of its own (in_use:)
  def test_tile_in_use_is_not_on_its_defaults
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'x',
                                         settings: { global_wiki_sidebar: { type: :text } }, in_use: -> { true }

    assert_not_predicate TILES.find('test_plugin', :wiki), :on_defaults?
  end

  def test_registering_again_replaces_the_tile
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'old'
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'new'

    assert_equal 'new', TILES.find('test_plugin', :wiki).partial
    assert_equal(1, TILES.all.count { |tile| tile.plugin == 'test_plugin' && tile.key == :wiki })
  end

  def test_unknown_topic_is_refused
    assert_raises ArgumentError do
      TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :unknown, partial: 'additionals/settings/wiki'
    end
  end

  def test_tile_with_a_condition_shows_only_while_it_is_met
    shown = true
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'x', if: -> { shown }

    assert TILES.find('test_plugin', :wiki)
    assert_equal [:wiki], test_plugin_keys

    shown = false

    assert_nil TILES.find('test_plugin', :wiki)
    assert_empty test_plugin_keys
    assert_equal [:wiki], TILES.of_plugin('test_plugin').map(&:key)
  end

  # A topic of a single plugin comes with the label its tiles declare
  def test_topic_of_a_plugin
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :test_topic, topic_label: :label_wiki, partial: 'x'

    assert_equal :label_wiki, TILES.topics[:test_topic]
  end

  # The plugin of a tile class is the one whose directory holds its file
  def test_plugin_of_a_tile_class
    assert_equal 'additionals', SettingsTiles::MacrosTile.plugin
    assert_equal %w[additionals help], [SettingsTiles::PluginHelpTile.plugin, SettingsTiles::PluginHelpTile.key.to_s]
  end

  # Topics follow the alphabet of the language of the user
  def test_topics_are_sorted_by_their_label
    %i[de en].each do |locale|
      labels = I18n.with_locale(locale) { TILES.all.map { |tile| TILES.topic_label tile.topic } }
      labels.uniq!

      assert_equal labels.sort_by { |label| I18n.transliterate(label).downcase }, labels, locale
    end
  end

  # Within a topic by label, an umlaut sorts with its letter
  def test_tiles_of_a_topic_are_sorted_by_their_label
    %w[Birne Ärger Apfel].each_with_index do |name, index|
      TILES.register 'test_plugin', :"sort#{index}", label: name, topic: :help, url: '/admin/info'
    end

    tiles = TILES.all.select { |tile| tile.plugin == 'test_plugin' }

    assert_equal(%w[Apfel Ärger Birne], tiles.map { |tile| TILES.label tile })
  ensure
    3.times { |index| TILES.unregister 'test_plugin', :"sort#{index}" }
  end

  # A plugin with settings of Redmine, not extended ones, leads to its page
  def test_plugin_with_settings_of_redmine_has_a_tile_to_them
    path = File.expand_path '../../fixtures', __FILE__
    Redmine::Plugin.register :settings_tiles_test do
      directory path
      name 'Tiles test'
      settings partial: 'settings/settings_tiles_test'
    end
    tile = TILES.all.detect { |t| t.plugin == 'settings_tiles_test' }

    assert_equal [:other_plugins, 'Tiles test', { controller: '/settings', action: 'plugin', id: 'settings_tiles_test' }],
                 [tile.topic, TILES.label(tile), tile.url]
    assert_not_predicate tile, :on_defaults?
    assert(TILES.all.none? { |t| t.topic == :other_plugins && t.plugin == 'additionals' })
  ensure
    Redmine::Plugin.unregister :settings_tiles_test
  end

  def test_label_names_the_plugin_only
    assert_raises ArgumentError do
      TILES.register 'test_plugin', :wiki, label: %i[label_settings_tile_help label_wiki], topic: :help, partial: 'x'
    end
  end

  def test_label_with_the_name_of_the_plugin
    TILES.register 'additionals', :test_help, label: %i[label_settings_tile_help], topic: :help, partial: 'x'

    assert_equal I18n.t(:label_settings_tile_help, name: 'Additionals'), TILES.label(TILES.find('additionals', :test_help))
  ensure
    TILES.unregister 'additionals', :test_help
  end

  # By convention <plugin without redmine_>/settings/<key>, none with url
  def test_partial_by_convention
    TILES.register 'redmine_test', :wiki, label: :label_wiki, topic: :issues
    TILES.register 'test_plugin', :macros, label: :label_wiki, topic: :issues, url: '/admin/info'

    assert_equal ['test/settings/wiki', nil], [TILES.find('redmine_test', :wiki).partial, TILES.find('test_plugin', :macros).partial]
  ensure
    TILES.unregister 'redmine_test', :wiki
  end

  def test_tile_has_either_a_partial_or_a_url
    assert_raises ArgumentError do
      TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'x', url: '/x'
    end
  end

  def test_tile_without_settings_has_no_form
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'x'
    TILES.register 'test_plugin', :macros, label: :label_macro_plural, topic: :issues, partial: 'x',
                                           settings: { hidden_macros_in_toolbar: { type: :list } }

    assert_not TILES.find('test_plugin', :wiki).form?
    assert_predicate TILES.find('test_plugin', :macros), :form?
  end

  def test_definitions_of_all_tiles_of_a_plugin
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'x',
                                         settings: { open_external_urls: { type: :boolean } }
    TILES.register 'test_plugin', :help, label: :label_help, topic: :help, partial: 'x',
                                         settings: { token: { type: :string, secret: true } }

    assert_equal %i[open_external_urls token], TILES.definitions('test_plugin').keys
  end

  private

  def test_plugin_keys
    TILES.all.filter_map { |tile| tile.key if tile.plugin == 'test_plugin' }
  end
end
