# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class AdditionalsSettingsControllerTest < Additionals::ControllerTest
  TILES = SettingsTiles

  def setup
    prepare_tests
    @request.session[:user_id] = 1
    TILES.register 'additionals', :test_wiki, label: :label_wiki, topic: :issues, icon: 'wiki-page',
                                              partial: 'additionals/settings/wiki',
                                              settings: { global_wiki_sidebar: { type: :text },
                                                          wiki_pdf_remove_title: { type: :boolean },
                                                          wiki_pdf_remove_attachments: { type: :boolean },
                                                          max_entries: { type: :integer, default: 10 } }
    TILES.register 'additionals', :test_macros, label: :label_macro_plural, topic: :issues,
                                                partial: 'additionals/settings/macros',
                                                settings: { hidden_macros_in_toolbar: { type: :list } }
    TILES.register 'additionals', :test_help, label: :label_help, topic: :help, partial: 'additionals/settings/web_apis'
  end

  def teardown
    %i[test_wiki test_macros test_help].each { |key| TILES.unregister 'additionals', key }
    super
  end

  def test_only_admins
    @request.session[:user_id] = 2
    wiki = { plugin_id: 'additionals', id: 'test_wiki' }

    get :index

    assert_response :forbidden

    get :show, params: wiki

    assert_response :forbidden

    patch :update, params: wiki.merge(settings: { global_wiki_sidebar: 'x' })

    assert_response :forbidden
    assert_empty AdditionalsSetting.values('additionals')
  end

  def test_index_shows_the_tiles_by_topic_with_their_plugin
    get :index

    assert_response :success
    topics = TILES.all.to_set(&:topic)

    assert_equal topics.map { |topic| TILES.topic_label topic }, css_select('.additionals-tiles-group h3').map(&:text)
    assert_select 'a.additionals-tile[href=?]', '/admin/extended_settings/additionals/test_wiki' do
      assert_select '.additionals-tile-plugin[title=?]', I18n.t(:label_settings_tile_plugin, plugin: 'Additionals')
    end
  end

  def test_index_offers_a_search_of_the_tiles
    get :index

    assert_select '[data-controller=additionals-tiles-search]' do
      assert_select 'input.additionals-tiles-search-field.livesearch[autofocus]' \
                    '[data-additionals-tiles-search-target=input][data-action=?][placeholder=?][aria-label=?]',
                    'input->additionals-tiles-search#filter keydown.enter->additionals-tiles-search#open',
                    I18n.t(:label_extended_settings_search_placeholder, example: I18n.t(:label_macro_plural)),
                    I18n.t(:label_search)
      assert_select '[aria-live=polite][aria-atomic=true]' do
        assert_select '.additionals-tiles-search-hint[hidden] strong[data-additionals-tiles-search-target=hitName]'
        assert_select '.hidden-for-sighted[hidden][data-additionals-tiles-search-target=none]', text: I18n.t(:label_no_data)
      end
      assert_select 'section.additionals-tiles-group[data-additionals-tiles-search-target=group]'
      assert_select 'a.additionals-tile[data-additionals-tiles-search-target=tile][href=?]',
                    '/admin/extended_settings/additionals/test_wiki' do |tile|
        assert_select '.additionals-tile-label[data-additionals-tiles-search-target=label]', text: I18n.t(:label_wiki)
        assert_equal(%w[global_wiki_sidebar wiki_pdf_remove_title wiki_pdf_remove_attachments max_entries],
                     JSON.parse(tile.first['data-additionals-tiles-search-settings']).pluck('key'))
      end
      assert_select 'a.additionals-tile:not([data-additionals-tiles-search-settings])[href=?]',
                    '/admin/extended_settings/additionals/test_help'
      assert_select 'p.nodata[hidden][data-additionals-tiles-search-target=empty]'
    end
    assert_select 'script[src*="additionals_tiles_search_controller"]', count: 1
  end

  def test_index_marks_tiles_on_their_defaults
    AdditionalsSetting.write 'additionals', { hidden_macros_in_toolbar: ['asciinema'] }

    get :index

    assert_select 'a.additionals-tile.additionals-tile-default[href=?]', '/admin/extended_settings/additionals/test_wiki'
    assert_select 'a.additionals-tile:not(.additionals-tile-default)[href=?]', '/admin/extended_settings/additionals/test_macros'
    assert_select '.additionals-tiles-legend', text: I18n.t(:label_settings_tiles_defaults_legend)
  end

  def test_index_filters_the_tiles_by_plugin
    TILES.register 'redmine_reporting', :test_other, label: :label_issue_plural, topic: :projects, url: '/admin/info'
    get :index, params: { plugin: 'additionals' }

    assert_response :success
    assert_select 'a.additionals-tile:not([hidden])[href=?]', '/admin/extended_settings/additionals/test_wiki'
    assert_select 'a.additionals-tile:not([hidden])[href=?]', '/admin/info', count: 0
    assert_equal TILES.all.select { |tile| tile.plugin == 'additionals' }.to_set { |tile| TILES.topic_label tile.topic },
                 css_select('.additionals-tiles-group:not([hidden]) h3').to_set(&:text)
    assert_select 'p.breadcrumb a[href=?]', '/admin/extended_settings', text: I18n.t(:label_extended_settings)
    assert_select 'h2', text: 'Additionals'
    assert_select 'select#plugin' do
      assert_select 'option[selected]', text: 'Additionals'
      assert_select 'option[value=""]', text: I18n.t(:label_all)
      assert_select 'option[value=redmine_reporting]'
    end
  ensure
    TILES.unregister 'redmine_reporting', :test_other
  end

  def test_index_filters_the_tiles_by_topic
    get :index, params: { topic: 'help' }

    assert_response :success
    assert_select 'a.additionals-tile:not([hidden])[href=?]', '/admin/extended_settings/additionals/test_help'
    assert_select 'a.additionals-tile:not([hidden])[href=?]', '/admin/extended_settings/additionals/test_wiki', count: 0
    assert_select '.additionals-tiles-group:not([hidden]) h3', count: 1
    assert_select 'p.breadcrumb a[href=?]', '/admin/extended_settings'
    assert_select 'h2', text: I18n.t(:label_help)
    # The search finds the others, too, with the title without filter
    assert_select 'a.additionals-tile', count: TILES.all.size
    assert_select 'a.additionals-tile[hidden][data-additionals-tiles-search-only][href=?]',
                  '/admin/extended_settings/additionals/test_wiki'
    assert_select 'select[data-additionals-tiles-search-target=filter]', count: 2
    assert_select '[data-additionals-tiles-search-target=unfiltered][hidden] h2', text: I18n.t(:label_extended_settings)
    # All topics stay on offer, also those without a tile of the filter
    assert_equal ['', *TILES.all.to_set(&:topic).map(&:to_s)], css_select('select#topic option').pluck('value')
    assert_select 'select#topic option[selected]', text: I18n.t(:label_help)
    assert_equal %w[topic plugin], css_select('form[onchange] select').pluck('name')
    # Tells which filter was chosen last
    assert_select 'form[onchange*=changed] input[type=hidden][name=changed]'
  end

  def test_index_filters_by_topic_and_plugin
    get :index, params: { topic: 'help', plugin: 'additionals' }

    assert_select 'select#topic option[selected][value=help]'
    assert_select 'select#plugin option[selected][value=additionals]'
    assert_select 'h2', text: "#{I18n.t :label_help} (Additionals)"
  end

  def test_index_keeps_the_filter_chosen_last_without_a_tile_for_both
    TILES.register 'redmine_reporting', :test_other, label: :label_issue_plural, topic: :projects, url: '/admin/info'
    TILES.register 'additionals', :test_topic, label: :label_wiki, topic: :test_topic, topic_label: :label_wiki, url: '/admin/info'
    filter = { plugin: 'redmine_reporting', topic: 'test_topic' }
    plugins = TILES.all.filter_map(&:plugin).to_set

    [filter, filter.merge(changed: 'topic')].each do |params|
      get(:index, params:)

      assert_select 'a.additionals-tile:not([hidden])', count: 1
      assert_select 'select#topic option[selected][value=test_topic]'
      assert_select 'select#plugin option[selected]', count: 0
      # All plugins stay on offer, also those without a tile in the topic
      assert_equal plugins, css_select('select#plugin option').pluck('value').compact_blank.to_set
    end

    get :index, params: filter.merge(changed: 'plugin')

    assert_select 'a.additionals-tile:not([hidden])', count: TILES.all.count { |tile| tile.plugin == 'redmine_reporting' }
    assert_select 'select#topic option[selected]', count: 0
    assert_select 'select#plugin option[selected][value=redmine_reporting]'
  ensure
    TILES.unregister 'redmine_reporting', :test_other
    TILES.unregister 'additionals', :test_topic
  end

  def test_index_shows_all_tiles_with_an_unknown_plugin
    get :index, params: { plugin: 'unknown', topic: 'unknown' }

    assert_response :success
    assert_select 'a.additionals-tile:not([hidden])', count: TILES.all.size
    assert_select 'select#plugin option[selected]', count: 0
    assert_select 'select#topic option[selected]', count: 0
    assert_select 'h2', text: I18n.t(:label_extended_settings)
  end

  def test_breadcrumb_leads_back_to_the_administration
    get :index

    assert_select 'p.breadcrumb a', 1
    assert_select 'p.breadcrumb a[href=?]', '/admin'
    assert_select 'h2', text: I18n.t(:label_extended_settings)

    get :show, params: { plugin_id: 'additionals', id: 'test_wiki' }

    assert_equal %w[/admin /admin/extended_settings /admin/extended_settings?topic=issues],
                 css_select('p.breadcrumb a').pluck('href')
    assert_select 'p.breadcrumb a', text: I18n.t(:label_issue_plural)
    assert_select 'h2', text: I18n.t(:label_wiki)
  end

  # The tabs of the settings of Redmine are tiles without the icon of a
  # plugin, first in their topic; a filter by plugin leaves them out
  def test_index_shows_the_tabs_of_redmine_as_tiles
    get :index, params: { topic: 'projects' }

    first = css_select('a.additionals-tile:not([hidden])').first

    assert_equal '/settings?tab=projects', first['href']
    assert_equal I18n.t(:label_settings_tile_redmine, tab: I18n.t(:label_project_plural)), first.text.squish
    assert_empty first.css('.additionals-tile-plugin')
    assert_includes JSON.parse(first['data-additionals-tiles-search-settings']),
                    { 'key' => 'default_projects_public', 'label' => I18n.t(:setting_default_projects_public) }

    get :index, params: { plugin: 'additionals' }

    assert_select 'a.additionals-tile:not([hidden])[href^="/settings?tab="]', count: 0
  end

  # Below the form: the tab of Redmine the tile complements and the other
  # tiles that complement it, not the tile itself
  def test_show_lists_the_related_settings
    TILES.register 'additionals', :test_wiki, label: :label_wiki, topic: :issues, partial: 'additionals/settings/wiki',
                                              redmine_settings: :projects,
                                              settings: { global_wiki_sidebar: { type: :text } }

    get :show, params: { plugin_id: 'additionals', id: 'test_wiki' }

    assert_select '.additionals-tiles-related', 1 do
      assert_select 'p', text: I18n.t(:label_settings_tiles_related)
      assert_select 'a.additionals-tile-related', count: SettingsTiles.related(TILES.find('additionals', :test_wiki)).size
      assert_select 'a.additionals-tile-related:first-child[href=?]', '/settings?tab=projects'
      assert_select 'a[data-additionals-tiles-search-settings]', count: 0
      assert_select 'a.additionals-tile-related[href=?]', '/admin/extended_settings/additionals/disabled_modules' do
        assert_select '.additionals-tile-plugin'
      end
      assert_select 'a[href=?]', '/admin/extended_settings/additionals/test_wiki', count: 0
    end
    assert_select 'link[rel=stylesheet][href*="additionals-tiles"]', count: 1

    get :show, params: { plugin_id: 'additionals', id: 'test_help' }

    assert_select '.additionals-tiles-related', count: 0
  end

  def test_tile_with_a_name_instead_of_a_locale_key
    get :show, params: { plugin_id: 'additionals', id: 'web_apis' }

    assert_select 'h2', text: 'Google Maps'
  end

  def test_save_gps_maps_rejects_an_address_without_placeholders
    patch :update,
          params: { plugin_id: 'additionals',
                    id: 'gps_maps',
                    settings: { gps_map_layers: ['', 'topo'], gps_map_server_url: 'https://tiles.example.com/map.png' } }

    assert_response :unprocessable_content
    assert_select '#errorExplanation li', text: "#{I18n.t :label_gps_map_server_url} is invalid"
    assert_equal %w[osm topo], Additionals.setting(:gps_map_layers)
  end

  def test_tiles_of_additionals_declare_their_fields
    assert_settings_tiles_declare_their_fields 'additionals'
  end

  def test_show_takes_the_extended_setting
    AdditionalsSetting.write 'additionals', { global_wiki_sidebar: 'extended' }

    get :show, params: { plugin_id: 'additionals', id: 'test_wiki' }

    assert_response :success
    assert_select 'form[action=?]', '/admin/extended_settings/additionals/test_wiki'
    assert_select 'textarea[name=?]', 'settings[global_wiki_sidebar]', text: 'extended'
    assert_select '#content form a[href=?]', '/admin/extended_settings', text: I18n.t(:button_cancel)
    assert_select 'form[data-controller=additionals-setting-anchor]'
    assert_select 'script[src*="additionals_setting_anchor_controller"]'
  end

  def test_show_leads_to_the_tiles_of_its_plugin
    get :show, params: { plugin_id: 'additionals', id: 'test_help' }

    assert_select 'link[rel=stylesheet][href*="additionals-tiles"]', count: 1
    assert_select '.contextual a.additionals-tile-plugin-link[href=?]', '/admin/extended_settings?plugin=additionals',
                  text: I18n.t(:label_settings_tile_plugin, plugin: 'Additionals')
  end

  def test_show_takes_the_default_of_a_reset_setting
    AdditionalsSetting.write 'additionals', { global_wiki_sidebar: 'extended' }
    AdditionalsSetting.write 'additionals', { global_wiki_sidebar: nil }

    get :show, params: { plugin_id: 'additionals', id: 'test_wiki' }

    assert_select 'textarea[name=?]', 'settings[global_wiki_sidebar]', text: ''
  end

  def test_show_tile_without_settings_has_no_form
    get :show, params: { plugin_id: 'additionals', id: 'test_help' }

    assert_response :success
    assert_select '#content form', 0
  end

  def test_tile_with_a_url_leads_to_its_page
    TILES.register 'additionals', :test_page, label: :label_information_plural, topic: :general, url: '/admin/info'

    get :index

    assert_select 'a.additionals-tile[href=?]', '/admin/info'

    get :show, params: { plugin_id: 'additionals', id: 'test_page' }

    assert_redirected_to '/admin/info'
  ensure
    TILES.unregister 'additionals', :test_page
  end

  def test_show_unknown_tile
    get :show, params: { plugin_id: 'additionals', id: 'unknown' }

    assert_response :not_found
  end

  def test_update_stores_typed_values_of_the_tile_only
    AdditionalsSetting.write 'additionals', { hidden_macros_in_toolbar: %w[child_pages] }
    plugin_settings = AdditionalsSetting.legacy_plugin_settings 'additionals'

    patch :update, params: { plugin_id: 'additionals', id: 'test_wiki',
                             settings: { global_wiki_sidebar: 'text', wiki_pdf_remove_title: '1', max_entries: '20',
                                         unknown: 'x' } }

    assert_redirected_to '/admin/extended_settings/additionals/test_wiki'
    assert_equal({ hidden_macros_in_toolbar: %w[child_pages], global_wiki_sidebar: 'text',
                   wiki_pdf_remove_title: true, max_entries: 20 },
                 AdditionalsSetting.values('additionals'))
    assert_equal plugin_settings, AdditionalsSetting.legacy_plugin_settings('additionals')
  end

  # A setting at its default follows a later change of the default
  def test_update_stores_no_value_left_at_its_default
    patch :update, params: { plugin_id: 'additionals', id: 'test_wiki',
                             settings: { global_wiki_sidebar: '', wiki_pdf_remove_title: '0', max_entries: '10' } }

    assert_redirected_to '/admin/extended_settings/additionals/test_wiki'
    assert_empty AdditionalsSetting.values('additionals')
  end

  def test_update_resets_a_value_set_back_to_its_default
    AdditionalsSetting.write 'additionals', { max_entries: 20, wiki_pdf_remove_attachments: true }

    patch :update, params: { plugin_id: 'additionals', id: 'test_wiki',
                             settings: { max_entries: '10', wiki_pdf_remove_attachments: '0' } }

    assert_equal({ max_entries: nil, wiki_pdf_remove_attachments: nil }, AdditionalsSetting.values('additionals'))
  end

  # Without a default a list is empty, emptied it is reset to it
  def test_update_resets_an_emptied_list
    AdditionalsSetting.write 'additionals', { hidden_macros_in_toolbar: %w[child_pages] }

    patch :update, params: { plugin_id: 'additionals', id: 'test_macros', settings: { hidden_macros_in_toolbar: [''] } }

    assert_equal({ hidden_macros_in_toolbar: nil }, AdditionalsSetting.values('additionals'))
  end

  def test_update_with_an_invalid_value_stores_nothing
    patch :update, params: { plugin_id: 'additionals', id: 'test_wiki',
                             settings: { global_wiki_sidebar: 'text', max_entries: 'many' } }

    assert_response :unprocessable_content
    assert_select '#errorExplanation li', 1
    assert_select '#errorExplanation li', text: /\A#{I18n.t :label_max_entries} /
    assert_select 'textarea[name=?]', 'settings[global_wiki_sidebar]', text: 'text'
    assert_empty AdditionalsSetting.values('additionals')
  end

  def test_show_sends_every_list_of_the_tile_empty_first
    get :show, params: { plugin_id: 'additionals', id: 'issues' }

    assert_response :success
    %w[issue_status_x issue_assign_to_x issue_auto_assign_status issue_timelog_required_tracker
       issue_timelog_required_status].each do |key|
      assert_select 'input[type=hidden][value=""][name=?]', "settings[#{key}][]", 1, key
    end
  end

  # A list the partial leaves out (e.g. shown on a condition) is not sent:
  # saving the tile keeps its value
  def test_show_sends_no_list_the_partial_leaves_out
    TILES.register 'additionals', :test_wiki, label: :label_wiki, topic: :issues, partial: 'additionals/settings/wiki',
                                              settings: { global_wiki_sidebar: { type: :text }, test_list: { type: :list } }

    get :show, params: { plugin_id: 'additionals', id: 'test_wiki' }

    assert_response :success
    assert_select 'input[name=?]', 'settings[test_list][]', 0
  end

  def test_update_empties_a_multiple_select
    AdditionalsSetting.write 'additionals', { issue_status_x: %w[1] }

    patch :update, params: { plugin_id: 'additionals', id: 'issues', settings: { issue_status_x: [''] } }

    assert_equal({ issue_status_x: nil }, AdditionalsSetting.values('additionals'))
  end

  def test_update_calls_after_save_with_the_changes
    calls = []
    TILES.register 'additionals', :test_wiki, label: :label_wiki, topic: :issues, partial: 'additionals/settings/wiki',
                                              settings: { global_wiki_sidebar: { type: :text } },
                                              after_save: lambda { |changes|
                                                calls << changes
                                                'rebuild needed'
                                              }

    patch :update, params: { plugin_id: 'additionals', id: 'test_wiki', settings: { global_wiki_sidebar: 'new' } }

    assert_equal [{ global_wiki_sidebar: [nil, 'new'] }], calls
    assert_equal 'rebuild needed', flash[:warning]
  end

  def test_update_tile_without_settings
    patch :update, params: { plugin_id: 'additionals', id: 'test_help', settings: { global_wiki_sidebar: 'x' } }

    assert_response :not_found
    assert_empty AdditionalsSetting.values('additionals')
  end
end
