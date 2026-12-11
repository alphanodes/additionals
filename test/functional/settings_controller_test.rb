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
end
