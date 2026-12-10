# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

class SettingsTilesTest < Additionals::TestCase
  TILES = Additionals::SettingsTiles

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

  def test_tiles_are_ordered_by_topic_then_label
    TILES.register 'test_plugin', :help, label: :label_help, topic: :help, partial: 'x'
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :issues, partial: 'x'
    TILES.register 'test_plugin', :macros, label: :label_macro_plural, topic: :issues, partial: 'x'

    assert_equal %i[macros wiki help], test_plugin_keys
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

  def test_topic_of_a_plugin_is_placed_after_a_shared_topic
    TILES.register_topic :test_topic, label: :label_wiki, after: :issues
    TILES.register 'test_plugin', :wiki, label: :label_wiki, topic: :test_topic, partial: 'x'
    keys = TILES.topics.keys

    assert_equal keys.index(:issues) + 1, keys.index(:test_topic)
  ensure
    TILES.unregister_topic :test_topic
  end

  def test_topic_of_a_plugin_needs_a_shared_topic_to_follow
    assert_raises ArgumentError do
      TILES.register_topic :test_topic, label: :label_wiki, after: :unknown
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
