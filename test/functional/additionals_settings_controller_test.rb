# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class AdditionalsSettingsControllerTest < Additionals::ControllerTest
  TILES = Additionals::SettingsTiles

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

  def test_breadcrumb_leads_back_to_the_administration
    get :index

    assert_select 'p.breadcrumb a', 1
    assert_select 'p.breadcrumb a[href=?]', '/admin'
    assert_select 'h2', text: I18n.t(:label_extended_settings)

    get :show, params: { plugin_id: 'additionals', id: 'test_wiki' }

    assert_equal %w[/admin /admin/extended_settings], css_select('p.breadcrumb a').pluck('href')
    assert_select 'h2', text: I18n.t(:label_wiki)
  end

  def test_tile_with_a_name_instead_of_a_locale_key
    get :show, params: { plugin_id: 'additionals', id: 'web_apis' }

    assert_select 'h2', text: 'Google Maps'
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

  def test_show_unknown_tile
    get :show, params: { plugin_id: 'additionals', id: 'unknown' }

    assert_response :not_found
  end

  def test_update_stores_typed_values_of_the_tile_only
    AdditionalsSetting.write 'additionals', { hidden_macros_in_toolbar: %w[child_pages] }
    plugin_settings = Setting.plugin_additionals.dup

    patch :update, params: { plugin_id: 'additionals', id: 'test_wiki',
                             settings: { global_wiki_sidebar: 'text', wiki_pdf_remove_title: '1', max_entries: '20',
                                         unknown: 'x' } }

    assert_redirected_to '/admin/extended_settings/additionals/test_wiki'
    assert_equal({ hidden_macros_in_toolbar: %w[child_pages], global_wiki_sidebar: 'text',
                   wiki_pdf_remove_title: true, max_entries: 20 },
                 AdditionalsSetting.values('additionals'))
    assert_equal plugin_settings, Setting.plugin_additionals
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

  def test_update_empties_a_multiple_select
    AdditionalsSetting.write 'additionals', { issue_status_x: %w[1] }

    patch :update, params: { plugin_id: 'additionals', id: 'issues', settings: { issue_status_x: [''] } }

    assert_equal({ issue_status_x: nil }, AdditionalsSetting.values('additionals'))
  end

  def test_update_tile_without_settings
    patch :update, params: { plugin_id: 'additionals', id: 'test_help', settings: { global_wiki_sidebar: 'x' } }

    assert_response :not_found
    assert_empty AdditionalsSetting.values('additionals')
  end
end
