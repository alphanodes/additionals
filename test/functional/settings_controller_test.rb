# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class SettingsControllerTest < Additionals::ControllerTest
  def setup
    prepare_tests
    @request.session[:user_id] = 1
  end

  # The settings of additionals are extended settings, its plugin settings of
  # Redmine are no longer read: they lead to the tiles of the plugin
  def test_plugin_settings_lead_to_the_extended_settings
    get :plugin, params: { id: 'additionals' }

    assert_redirected_to '/admin/extended_settings?plugin=additionals'

    post :plugin, params: { id: 'additionals', settings: { global_footer: 'x' } }

    assert_redirected_to '/admin/extended_settings?plugin=additionals'
    assert_nil Additionals.setting(:global_footer)
  end

  # A tab of Redmine lists the tiles that complement it below its own form
  def test_tab_shows_the_tiles_that_complement_it
    get :edit, params: { tab: 'projects' }

    assert_response :success
    assert_select '#tab-content-projects' do
      assert_select 'form input[name=?]', 'settings[default_projects_public]'
      assert_select '.additionals-tiles-related a.additionals-tile-related[href=?]',
                    '/admin/extended_settings/additionals/disabled_modules'
      assert_select '.additionals-tiles-related a[href^="/settings"]', count: 0
    end
    assert_select '#tab-content-users .additionals-tiles-related', count: 0
    assert_select 'link[rel=stylesheet][href*="additionals-tiles"]', count: 1
  end

  # The search of the extended settings leads to a field of a tab of Redmine
  # with a tile (#setting-<name>), also of one no tile complements
  def test_tabs_lead_to_the_field_of_a_setting
    get :edit, params: { tab: 'users' }

    assert_select '#tab-content-users > [data-controller=additionals-setting-anchor] form input[name=?]',
                  'settings[max_additional_emails]'
    assert_select '#tab-content-projects > [data-controller=additionals-setting-anchor]'
    assert_select 'script[src*="additionals_setting_anchor_controller"]', count: 1
  end
end
