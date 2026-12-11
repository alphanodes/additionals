# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class RedminePluginTest < Additionals::TestCase
  def test_plugin_with_extended_settings_is_configurable
    plugin = Redmine::Plugin.find :additionals

    assert_nil plugin.settings
    assert_predicate plugin, :configurable?
  end

  # A code reload registers all plugins anew on the patched class, the
  # registration must not take a plugin with extended settings for one with
  # a settings partial
  def test_plugin_with_extended_settings_while_registered
    assert_not Redmine::Plugin.send(:new, :additionals).configurable?
  end

  # Other plugins register as in Redmine and stay configurable through a
  # settings partial only
  def test_plugin_with_settings_of_redmine
    register_plugin :additionals_with_partial, plugin_settings: { default: {}, partial: 'other_plugin_settings' }
    register_plugin :additionals_with_defaults, plugin_settings: { default: {} }
    register_plugin :additionals_without_settings

    assert_predicate Redmine::Plugin.find(:additionals_with_partial), :configurable?
    assert_not Redmine::Plugin.find(:additionals_with_defaults).configurable?
    assert_not Redmine::Plugin.find(:additionals_without_settings).configurable?
  ensure
    %i[additionals_with_partial additionals_with_defaults additionals_without_settings].each do |id|
      Redmine::Plugin.unregister id
      Setting.available_settings.delete "plugin_#{id}"
    end
  end

  private

  def register_plugin(id, plugin_settings: nil)
    Redmine::Plugin.register id do
      directory Rails.root.join('test/fixtures/plugins/other_plugin').to_s
      settings plugin_settings if plugin_settings
    end
  end
end
