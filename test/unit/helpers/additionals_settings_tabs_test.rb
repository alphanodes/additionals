# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

# The tabs of the settings of Redmine as SettingsHelperPatch changes them (the
# name of the class of Redmine's own test would clash)
class AdditionalsSettingsTabsTest < Additionals::TestCase
  def setup
    prepare_tests
    SettingsTiles.register 'test_plugin', :remote, label: :label_wiki, topic: :issues, url: '/admin/info',
                                                   redmine_settings: :remote
  end

  def teardown
    SettingsTiles.unregister 'test_plugin', :remote
  end

  # A tab of Redmine with a tile is rendered within the partial of additionals
  # once, also where another plugin keeps the tabs and they come back wrapped;
  # a tab without a partial (e.g. one of a url) stays as it is
  def test_tabs_are_wrapped_once
    helper = Class.new do
      def administration_settings_tabs
        @administration_settings_tabs ||= [{ name: 'projects', partial: 'settings/projects', label: :label_project_plural },
                                           { name: 'remote', url: '/remote', label: :label_wiki }]
      end
    end
    helper.prepend Additionals::Patches::SettingsHelperPatch::InstanceOverwriteMethods
    view = helper.new
    view.administration_settings_tabs
    projects, remote = view.administration_settings_tabs

    assert_equal %w[additionals/settings_tab_with_tiles settings/projects], projects.values_at(:partial, :redmine_partial)
    assert_equal({ name: 'remote', url: '/remote', label: :label_wiki }, remote)
  end
end
