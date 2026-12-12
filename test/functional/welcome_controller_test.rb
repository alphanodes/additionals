# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class ViewWelcomeIndexTopRenderOn < Redmine::Hook::ViewListener
  render_on :view_welcome_index_top, inline: '<div class="test">Example text</div>'
end

class ViewWelcomeIndexBottomRenderOn < Redmine::Hook::ViewListener
  render_on :view_welcome_index_bottom, inline: '<div class="test">Example text</div>'
end

class ViewDashboardTopRenderOn < Redmine::Hook::ViewListener
  render_on :view_dashboard_top, inline: '<div class="test">Example text</div>'
end

class ViewDashboardBottomRenderOn < Redmine::Hook::ViewListener
  render_on :view_dashboard_bottom, inline: '<div class="test">Example text</div>'
end

class WelcomeControllerTest < Additionals::ControllerTest
  def setup
    Setting.default_language = 'en'
  end

  # A multiple select only submits the options that are marked, and the columns a block
  # was given sit in the right-hand list unmarked. Without this the choice never reaches
  # the server and the block silently keeps the columns of its query.
  def test_block_settings_form_marks_its_selected_options_on_submit
    # The settings forms show on an unlocked dashboard only
    dashboards(:system_default_welcome).update_column :locked, false
    @request.session[:user_id] = 1
    get :index

    assert_response :success
    assert_select 'form[action*=?][onsubmit*=?]', 'update_layout_setting', 'selected_'
  end

  # The lock of a locked dashboard unlocks it like the entry of the actions menu
  def test_lock_of_a_locked_dashboard_unlocks_it
    @request.session[:user_id] = 1
    get :index

    assert_response :success
    path = unlock_dashboard_path(dashboards(:system_default_welcome))

    assert_select 'a.dashboard-locked[href=?][data-method=put][data-confirm]', path
    assert_select 'a.icon-unlock[href=?]', path
  end

  def test_no_lock_for_those_who_cannot_edit_the_dashboard
    @request.session[:user_id] = 2
    get :index

    assert_response :success
    assert_select 'a.dashboard-locked', 0
  end

  # Blocks added without a page reload bring the toolbar call of their text field, but
  # not the head of the toolbar, which the page has to provide. wikiImageMimeTypes
  # is part of that head with the jsToolBar library (Redmine 7.0) and with the
  # server rendered toolbar (https://www.redmine.org/issues/43259) alike.
  def test_index_loads_wiki_toolbar_on_editable_dashboard
    @request.session[:user_id] = 1
    get :index,
        params: { dashboard_id: dashboards(:private_welcome) }

    assert_response :success
    assert_select 'head script', text: /wikiImageMimeTypes/
  end

  def test_index_without_wiki_toolbar_on_not_editable_dashboard
    @request.session[:user_id] = 4
    get :index

    assert_response :success
    assert_select 'head script', text: /wikiImageMimeTypes/, count: 0
  end

  def test_show_with_left_text_block
    @request.session[:user_id] = 4
    get :index

    assert_response :success
    assert_select 'div#list-left div#block-text', text: /example text/
  end

  def test_show_with_right_text_block
    @request.session[:user_id] = 4
    get :index

    assert_response :success
    assert_select 'div#list-right div#block-text__1', text: /example text/
  end

  def test_empty_full_width_group_skipped_on_locked_dashboard
    # system_default_welcome is locked (not sortable) and has no bottom blocks:
    # the empty full-width bottom receiver must be skipped (GitHub #112), while
    # the populated top and column groups stay present.
    @request.session[:user_id] = 4
    get :index

    assert_response :success
    assert_select 'div#list-top'
    assert_select 'div#list-left'
    assert_select 'div#list-bottom', count: 0
    # nothing to drag on a locked dashboard
    assert_select 'div.block-receiver[data-controller]', count: 0
  end

  def test_empty_column_groups_skipped_when_both_empty_on_locked_dashboard
    # top_only_welcome is locked and has content only in the top group: with both
    # 50% columns empty there is no sibling to stretch, so left/right (and the
    # empty bottom) are skipped while the populated top stays present (GitHub #112).
    @request.session[:user_id] = 4
    get :index, params: { dashboard_id: dashboards(:top_only_welcome) }

    assert_response :success
    assert_select 'div#list-top'
    assert_select 'div#list-left', count: 0
    assert_select 'div#list-right', count: 0
    assert_select 'div#list-bottom', count: 0
  end

  def test_show_with_hook_view_welcome_index_top
    Redmine::Hook.add_listener ViewWelcomeIndexTopRenderOn
    @request.session[:user_id] = 4
    get :index

    assert_select 'div.test', text: 'Example text'
  end

  def test_show_with_hook_view_welcome_index_bottom
    Redmine::Hook.add_listener ViewWelcomeIndexBottomRenderOn
    @request.session[:user_id] = 4
    get :index

    assert_select 'div.test', text: 'Example text'
  end

  def test_show_with_hook_view_dashboard_top
    Redmine::Hook.add_listener ViewDashboardTopRenderOn
    @request.session[:user_id] = 4
    get :index

    assert_select 'div.test', text: 'Example text'
  end

  def test_show_with_hook_view_dashboard_bottom
    Redmine::Hook.add_listener ViewDashboardBottomRenderOn
    @request.session[:user_id] = 4
    get :index

    assert_select 'div.test', text: 'Example text'
  end

  def test_show_index_with_help_menu
    skip 'not tested if hrm is active' if AdditionalsPlugin.active_hrm?

    with_plugin_settings 'additionals', remove_help: 0 do
      @request.session[:user_id] = 1
      get :index

      assert_top_menu 'a.help'
    end
  end

  def test_show_index_without_help_menu
    skip 'not tested if hrm is active' if AdditionalsPlugin.active_hrm?

    with_plugin_settings 'additionals', remove_help: 1 do
      @request.session[:user_id] = 1
      get :index

      assert_top_menu 'a.help', count: 0
    end
  end

  def test_index_with_invalid_dashboard
    get :index,
        params: { dashboard_id: 444 }

    assert_response :missing
  end

  def test_index_with_public_project_dashboard
    get :index,
        params: { dashboard_id: dashboards(:public_project) }

    assert_response :missing
  end

  # A saved query whose SQL fails, e.g. with a filter on a column of a plugin
  # that is not installed: the block shows the error, not the whole page
  def test_index_with_a_query_block_of_a_broken_query
    @request.session[:user_id] = 1
    query = IssueQuery.new name: 'Broken', user: users(:users_001), visibility: Query::VISIBILITY_PUBLIC,
                           filters: { 'missing_column' => { operator: '=', values: ['1'] } }
    query.save! validate: false
    dashboard = Dashboard.create! name: 'Broken query', dashboard_type: DashboardContentWelcome::TYPE_NAME,
                                  author: users(:users_001), visibility: Dashboard::VISIBILITY_PUBLIC,
                                  layout: { 'top' => %w[issuequery] },
                                  layout_settings: { 'issuequery' => { query_id: query.id.to_s } }

    get :index, params: { dashboard_id: dashboard.id }

    assert_response :success
  end
end
