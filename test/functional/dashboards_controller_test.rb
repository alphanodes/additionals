# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

# A dashboard type with a page of its own that no user may use. Dashboard
# constantizes DashboardContent<name>, so the class lives at the top level.
class DashboardContentForbiddenStub < DashboardContent
  TYPE_NAME = 'ForbiddenStubDashboard'

  def self.blocks_accessible?(_user) = false
end

# A dashboard type with a page of its own, here My page of Core
class DashboardContentPageStub < DashboardContent
  TYPE_NAME = 'PageStubDashboard'
  ROUTE_HELPER = 'my_page_path'
end

# A dashboard type whose page always shows its sidebar, without visibility by roles
class DashboardContentSidebarFormStub < DashboardContent
  TYPE_NAME = 'SidebarFormStubDashboard'

  class << self
    def sidebar_always_shown? = true
    def role_visibility? = false
  end
end

class DashboardsControllerTest < Additionals::ControllerTest
  include CrudControllerBase

  def setup
    prepare_tests

    @user = users :users_002
    @user_without_permission = users :users_004

    @crud = { form: :dashboard,
              show_assert_response: :redirect,
              index_assert_response: :redirect,
              create_params: { name: 'tester board',
                               enable_sidebar: true,
                               dashboard_type: DashboardContentWelcome::TYPE_NAME,
                               author_id: @user.id },
              create_assert_equals: { name: 'tester board' },
              create_assert: %i[enable_sidebar],
              edit_assert_select: ['form#dashboard-form'],
              update_params: { name: 'changed',
                               enable_sidebar: true },
              update_assert_equals: { name: 'changed' },
              update_assert: %i[enable_sidebar],
              entity: dashboards(:private_welcome2),
              delete_redirect_to: home_url }
  end

  def test_unlock_welcome_system_dashboard
    @request.session[:user_id] = 1

    dashboard = dashboards :system_default_welcome

    put :update,
        params: { id: dashboard.id,
                  dashboard: { locked: false } }

    assert_response :redirect

    dashboard.reload

    assert_not dashboard.locked
  end

  def test_unlock_project_system_dashboard
    @request.session[:user_id] = 1

    dashboard = dashboards :system_default_project

    put :update,
        params: { id: dashboard.id,
                  dashboard: { locked: false,
                               content_project_id: 1 } }

    assert_response :redirect

    dashboard.reload

    assert_not dashboard.locked
  end

  def test_update_project_system_dashboard_with_project_should_not_possible
    @request.session[:user_id] = 1

    dashboard = dashboards :system_default_project

    assert_raises Dashboard::ProjectSystemDefaultChangeException do
      put :update,
          params: { id: dashboard.id,
                    dashboard: { locked: false,
                                 project_id: 1,
                                 content_project_id: 1 } }
    end
  end

  def test_new_with_copy_param_should_copy_dashboard
    @request.session[:user_id] = @user.id

    source = dashboards :private_welcome2
    source.update! description: 'Source description',
                   enable_sidebar: true

    get :new, params: { copy: source.id }

    assert_response :success
    assert_select 'form#dashboard-form' do
      # Name input should exist but we don't check for empty value (no value attribute when empty)
      assert_select 'input[name="dashboard[name]"]'
      # Description should be copied
      assert_select 'textarea[name="dashboard[description]"]', text: source.description
      # enable_sidebar should be copied (checked)
      assert_select 'input[name="dashboard[enable_sidebar]"][type="checkbox"][checked="checked"]'
      # dashboard_type should be set
      assert_select "input[name='dashboard[dashboard_type]'][value='#{source.dashboard_type}']"
    end
  end

  def test_new_with_copy_param_for_project_dashboard_should_copy
    @request.session[:user_id] = @user.id

    source = dashboards :private_project2
    source.update! description: 'Project dashboard description'

    get :new, params: { project_id: source.project_id, copy: source.id }

    assert_response :success
    assert_select 'form#dashboard-form' do
      # Description should be copied
      assert_select 'textarea[name="dashboard[description]"]', text: source.description
    end
  end

  def test_new_with_invalid_copy_param_should_render_empty_form
    @request.session[:user_id] = @user.id

    get :new, params: { copy: 99_999 }

    assert_response :success
    assert_select 'form#dashboard-form' do
      # Description should be empty
      assert_select 'textarea[name="dashboard[description]"]', text: ''
    end
  end

  def test_new_with_unknown_dashboard_type_renders_form
    @request.session[:user_id] = @user.id

    get :new, params: { dashboard_type: 'DashboardContentWelcome' }

    assert_response :success
  end

  def test_create_with_unknown_dashboard_type_should_not_create_dashboard
    @request.session[:user_id] = @user.id

    assert_no_difference 'Dashboard.count' do
      post :create, params: { dashboard: { name: 'Unknown type', dashboard_type: 'DashboardContentWelcome' } }
    end
  end

  # A type restricted to some users (e.g. a page for admins) is not theirs to create
  def test_new_with_a_type_the_user_may_not_use_is_forbidden
    @request.session[:user_id] = @user.id

    get :new, params: { dashboard_type: DashboardContentForbiddenStub::TYPE_NAME }

    assert_response :forbidden
  end

  def test_create_with_a_type_the_user_may_not_use_is_forbidden
    @request.session[:user_id] = @user.id

    assert_no_difference 'Dashboard.count' do
      post :create, params: { dashboard: { name: 'Forbidden', dashboard_type: DashboardContentForbiddenStub::TYPE_NAME } }
    end
    assert_response :forbidden
  end

  def test_new_offers_the_sidebar_option_only_where_it_applies
    @request.session[:user_id] = 1

    get :new, params: { dashboard_type: DashboardContentWelcome::TYPE_NAME }

    assert_select 'input[name="dashboard[enable_sidebar]"]'

    get :new, params: { dashboard_type: DashboardContentSidebarFormStub::TYPE_NAME }

    assert_select 'input[name="dashboard[enable_sidebar]"]', count: 0
  end

  def test_new_offers_visibility_by_roles_only_where_it_applies
    @request.session[:user_id] = 1

    get :new, params: { dashboard_type: DashboardContentWelcome::TYPE_NAME }

    assert_select 'input[name="dashboard[visibility]"][value="1"]'

    get :new, params: { dashboard_type: DashboardContentSidebarFormStub::TYPE_NAME }

    assert_select 'input[name="dashboard[visibility]"][value="1"]', count: 0
    assert_select 'input[name="dashboard[role_ids][]"]', count: 0
  end

  def test_destroy_returns_to_the_page_of_the_dashboard_type
    @request.session[:user_id] = 1
    dashboard = Dashboard.create! name: 'Page', dashboard_type: DashboardContentPageStub::TYPE_NAME, author_id: 1,
                                  visibility: Dashboard::VISIBILITY_PUBLIC
    delete :destroy, params: { id: dashboard.id }

    assert_redirected_to '/my/page'
  end

  def test_create_with_unknown_dashboard_type_shows_error
    @request.session[:user_id] = @user.id

    post :create, params: { dashboard: { name: 'Unknown type', dashboard_type: 'DashboardContentWelcome' } }

    assert_select '#errorExplanation'
  end

  def test_new_with_copy_param_should_not_copy_invisible_dashboard
    # SECURITY TEST: User must not be able to copy dashboards they cannot see
    # Dashboard blocks may contain sensitive data (credentials, API keys)
    other_user = users :users_003
    @request.session[:user_id] = other_user.id

    # private_welcome is a private dashboard owned by user 1, invisible to user 3
    source = dashboards :private_welcome
    source.update! description: 'Contains sensitive block settings'

    get :new, params: { copy: source.id }

    assert_response :success
    assert_select 'form#dashboard-form' do
      # Dashboard should NOT have copied the private dashboard's description
      assert_select 'textarea[name="dashboard[description]"]', text: ''
    end
  end

  def test_create_from_copy_should_create_new_dashboard
    @request.session[:user_id] = @user.id

    source = dashboards :private_welcome2
    source.update! description: 'Original description',
                   enable_sidebar: true,
                   layout: { left: %w[welcome], right: %w[news] }

    assert_difference 'Dashboard.count', 1 do
      post :create, params: {
        dashboard: {
          name: 'Copied Dashboard',
          dashboard_type: source.dashboard_type,
          description: source.description,
          enable_sidebar: source.enable_sidebar
        }
      }
    end

    assert_response :redirect

    new_dashboard = Dashboard.last

    assert_equal 'Copied Dashboard', new_dashboard.name
    assert_equal source.description, new_dashboard.description
    assert_equal source.enable_sidebar, new_dashboard.enable_sidebar
    assert_equal @user.id, new_dashboard.author_id
  end

  def test_create_from_copy_should_copy_layout_blocks
    @request.session[:user_id] = @user.id

    source = dashboards :private_welcome2
    source.update! layout: { 'left' => %w[welcome], 'right' => %w[news], 'top' => %w[activity] },
                   layout_settings: { 'activity' => { max_entries: '15' } }

    assert_difference 'Dashboard.count', 1 do
      post :create, params: {
        copy: source.id,
        dashboard: {
          name: 'Dashboard with copied blocks',
          dashboard_type: source.dashboard_type
        }
      }
    end

    assert_response :redirect

    new_dashboard = Dashboard.last

    assert_equal source.layout, new_dashboard.layout
    assert_equal source.layout_settings, new_dashboard.layout_settings
    assert_includes new_dashboard.layout['top'], 'activity'
    assert_equal '15', new_dashboard.layout_settings['activity'][:max_entries]
  end

  def test_new_with_copy_param_should_not_copy_non_editable_dashboard
    # SECURITY TEST: User must have EDIT permission to copy a dashboard
    # visible? is not enough - editable? is required because block settings may contain credentials
    @request.session[:user_id] = @user.id

    # system_default_welcome is PUBLIC (visibility: 2) and owned by user 1
    # @user (user 2) can SEE it but cannot EDIT it (not author, not admin)
    source = dashboards :system_default_welcome
    source.update! description: 'Contains sensitive API keys in block settings'

    assert source.visible?(@user), 'Dashboard should be visible to user'
    assert_not source.editable?(@user), 'Dashboard should NOT be editable by user'

    get :new, params: { copy: source.id }

    assert_response :success
    assert_select 'form#dashboard-form' do
      # Dashboard should NOT have copied the non-editable dashboard's data
      assert_select 'textarea[name="dashboard[description]"]', text: ''
    end
  end

  def test_create_from_copy_should_not_copy_layout_from_non_editable_dashboard
    # SECURITY TEST: Blocks should not be copied from non-editable dashboards
    @request.session[:user_id] = @user.id

    # system_default_welcome is PUBLIC but owned by user 1, not editable by @user
    source = dashboards :system_default_welcome

    assert source.visible?(@user), 'Dashboard should be visible'
    assert_not source.editable?(@user), 'Dashboard should NOT be editable'

    original_layout = source.layout.deep_dup

    assert_difference 'Dashboard.count', 1 do
      post :create, params: {
        copy: source.id,
        dashboard: {
          name: 'Attempted copy of non-editable dashboard',
          dashboard_type: DashboardContentWelcome::TYPE_NAME
        }
      }
    end

    new_dashboard = Dashboard.last

    # Layout should NOT be copied from the non-editable source
    assert_not_equal original_layout, new_dashboard.layout
  end

  def test_lock_action_registered_in_save_dashboards_permission
    # IMPORTANT: lock action must be registered in save_dashboards permission
    # Without this, the action is not properly documented in Redmine's permission system
    permission = Redmine::AccessControl.permission :save_dashboards

    assert_not_nil permission, 'save_dashboards permission should exist'
    assert_includes permission.actions, 'dashboards/lock',
                    'lock action must be registered in save_dashboards permission'
  end

  def test_unlock_action_registered_in_save_dashboards_permission
    # IMPORTANT: unlock action must be registered in save_dashboards permission
    permission = Redmine::AccessControl.permission :save_dashboards

    assert_not_nil permission, 'save_dashboards permission should exist'
    assert_includes permission.actions, 'dashboards/unlock',
                    'unlock action must be registered in save_dashboards permission'
  end

  def test_lock_action_registered_in_share_dashboards_permission
    # IMPORTANT: lock action must be registered in share_dashboards permission
    permission = Redmine::AccessControl.permission :share_dashboards

    assert_not_nil permission, 'share_dashboards permission should exist'
    assert_includes permission.actions, 'dashboards/lock',
                    'lock action must be registered in share_dashboards permission'
  end

  def test_unlock_action_registered_in_share_dashboards_permission
    # IMPORTANT: unlock action must be registered in share_dashboards permission
    permission = Redmine::AccessControl.permission :share_dashboards

    assert_not_nil permission, 'share_dashboards permission should exist'
    assert_includes permission.actions, 'dashboards/unlock',
                    'unlock action must be registered in share_dashboards permission'
  end

  def test_lock_dashboard_as_author
    # User 2 is author of private_welcome2 and has save_dashboards permission
    @request.session[:user_id] = @user.id

    dashboard = dashboards :private_welcome2

    assert_equal @user.id, dashboard.author_id, 'Test user should be the dashboard author'
    assert_not @user.admin?, 'Test user should not be admin'
    assert_not dashboard.locked?, 'Dashboard should not be locked initially'

    put :lock, params: { id: dashboard.id }

    assert_response :redirect
    dashboard.reload

    assert dashboard.locked?, 'Dashboard should be locked after lock action'
  end

  def test_lock_dashboard_as_non_author
    # User 4 is not author and not admin - should be forbidden
    @request.session[:user_id] = @user_without_permission.id

    dashboard = dashboards :private_welcome2

    assert_not_equal @user_without_permission.id, dashboard.author_id, 'Test user should not be the author'
    assert_not @user_without_permission.admin?, 'Test user should not be admin'

    put :lock, params: { id: dashboard.id }

    assert_response :forbidden
    dashboard.reload

    assert_not dashboard.locked?, 'Dashboard should remain unlocked'
  end

  def test_unlock_dashboard_as_author
    @request.session[:user_id] = @user.id

    dashboard = dashboards :private_welcome2
    dashboard.update! locked: true

    assert_equal @user.id, dashboard.author_id, 'Test user should be the dashboard author'
    assert_not @user.admin?, 'Test user should not be admin'
    assert dashboard.locked?, 'Dashboard should be locked initially'

    put :unlock, params: { id: dashboard.id }

    assert_response :redirect
    dashboard.reload

    assert_not dashboard.locked?, 'Dashboard should be unlocked after unlock action'
  end

  def test_unlock_dashboard_as_non_author
    @request.session[:user_id] = @user_without_permission.id

    dashboard = dashboards :private_welcome2
    dashboard.update! locked: true

    assert_not_equal @user_without_permission.id, dashboard.author_id, 'Test user should not be the author'
    assert_not @user_without_permission.admin?, 'Test user should not be admin'

    put :unlock, params: { id: dashboard.id }

    assert_response :forbidden
    dashboard.reload

    assert dashboard.locked?, 'Dashboard should remain locked'
  end

  def test_lock_project_dashboard_as_author
    @request.session[:user_id] = @user.id

    dashboard = dashboards :private_project2

    assert_equal @user.id, dashboard.author_id, 'Test user should be the dashboard author'
    assert_not @user.admin?, 'Test user should not be admin'
    assert_not dashboard.locked?, 'Dashboard should not be locked initially'

    put :lock, params: { project_id: dashboard.project_id, id: dashboard.id }

    assert_response :redirect
    dashboard.reload

    assert dashboard.locked?, 'Dashboard should be locked after lock action'
  end

  def test_unlock_project_dashboard_as_author
    @request.session[:user_id] = @user.id

    dashboard = dashboards :private_project2
    dashboard.update! locked: true

    assert_equal @user.id, dashboard.author_id, 'Test user should be the dashboard author'
    assert_not @user.admin?, 'Test user should not be admin'

    put :unlock, params: { project_id: dashboard.project_id, id: dashboard.id }

    assert_response :redirect
    dashboard.reload

    assert_not dashboard.locked?, 'Dashboard should be unlocked after unlock action'
  end

  # Private dashboards may hold credentials in their block settings, which
  # admins must not reach through the dashboard of another user.
  def test_edit_private_dashboard_of_other_user_denied_for_admin
    @request.session[:user_id] = 1

    get :edit, params: { id: dashboards(:private_welcome2).id }

    assert_response :forbidden
  end

  # Layout and block settings belong to those who may edit the dashboard,
  # seeing a public dashboard is not enough.
  def test_update_layout_setting_requires_editable_dashboard
    @request.session[:user_id] = 2

    post :update_layout_setting, params: { id: dashboards(:public_welcome).id,
                                           settings: { 'text' => { 'text' => 'Changed' } } }

    assert_response :forbidden
  end

  # The settings forms are shown only on an unlocked dashboard
  def test_update_layout_setting_on_locked_dashboard_for_editor
    @request.session[:user_id] = 1

    post :update_layout_setting, params: { id: dashboards(:system_default_welcome).id,
                                           settings: { 'text' => { 'text' => 'Changed' } } }

    assert_response :forbidden
  end

  # Like add_block: settings of a block the user cannot use here do not
  # change, e.g. of a service that is disabled
  def test_update_layout_setting_of_a_block_not_available_here
    @request.session[:user_id] = 1

    post :update_layout_setting, params: { id: dashboards(:public_welcome).id,
                                           settings: { 'projectinformation' => { 'title' => 'Changed' } } }

    assert_response :not_found
  end

  def test_add_block_requires_editable_dashboard
    @request.session[:user_id] = 2

    post :add_block, params: { id: dashboards(:public_welcome).id, block: 'news' }

    assert_response :forbidden
  end

  def test_add_block_on_own_dashboard
    @request.session[:user_id] = 2

    post :add_block, params: { id: dashboards(:private_welcome2).id, block: 'news' }

    assert_response :redirect
  end

  # A dashboard for all projects shows the project of the request: not one
  # its author may not see
  def test_add_block_for_a_project_the_author_may_not_see
    dashboard = Dashboard.create! name: 'All projects', dashboard_type: DashboardContentProject::TYPE_NAME,
                                  author: users(:users_003), visibility: Dashboard::VISIBILITY_PRIVATE,
                                  layout: { 'left' => %w[projectissues] }
    @request.session[:user_id] = 3

    post :add_block, params: { id: dashboard.id, project_id: projects(:projects_002).identifier, block: 'projectmembers' }, xhr: true

    assert_response :forbidden
  end

  def test_add_block_on_locked_dashboard_for_editor
    @request.session[:user_id] = 1

    post :add_block, params: { id: dashboards(:system_default_welcome).id, block: 'news' }

    assert_response :forbidden
  end

  def test_remove_block_requires_editable_dashboard
    @request.session[:user_id] = 2

    post :remove_block, params: { id: dashboards(:public_welcome).id, block: 'news' }

    assert_response :forbidden
  end

  def test_order_blocks_requires_editable_dashboard
    @request.session[:user_id] = 2

    post :order_blocks, params: { id: dashboards(:public_welcome).id, group: 'left', blocks: %w[news] }

    assert_response :forbidden
  end

  def test_update_layout_setting_renders_template_directives_for_html
    @request.session[:user_id] = 1
    @request.headers['Accept'] = 'text/html'
    @request.headers['X-Requested-With'] = 'XMLHttpRequest'

    dashboard = dashboards :system_default_welcome
    dashboard.update_column :locked, false

    post :update_layout_setting,
         params: { id: dashboard.id,
                   settings: { 'text' => { 'title' => 'Updated', 'text' => 'New text' } } }

    assert_response :success
    assert_equal 'text/html', response.media_type
    assert_select 'template[data-remote-update-reveal][data-remote-update-action=?][data-remote-update-target=?]', 'replace', '#block-text'
  end

  def test_update_layout_setting_with_invalid_setting_is_unprocessable
    post_feed_settings 'max_entries' => '500'

    assert_response :unprocessable_content
  end

  def test_update_layout_setting_with_settings_that_are_no_object_is_unprocessable
    dashboard = post_feed_settings({})
    post :update_layout_setting, params: { id: dashboard.id, settings: { 'feed' => 'x' } }

    assert_response :unprocessable_content
  end

  def test_update_layout_setting_with_invalid_setting_shows_the_error_in_the_form
    post_feed_settings 'max_entries' => '500'

    assert_select 'template[data-remote-update-reveal][data-remote-update-action=?][data-remote-update-target=?]',
                  'prepend', '#feed-settings'
  end

  def test_update_layout_setting_with_invalid_setting_names_the_setting
    post_feed_settings 'max_entries' => '500'

    assert_includes response.body, "#{I18n.t :label_max_entries} #{I18n.t 'activerecord.errors.messages.less_than_or_equal_to', count: 100}"
  end

  def test_update_layout_setting_with_invalid_setting_saves_nothing
    dashboard = post_feed_settings 'max_entries' => '500'

    assert_equal({ url: 'https://example.org/stored' }, dashboard.reload.layout_settings['feed'])
  end

  def test_update_layout_setting_drops_unknown_settings
    dashboard = post_feed_settings 'chart' => 'pie'

    assert_equal({ url: 'https://example.org/feed' }, dashboard.reload.layout_settings['feed'])
  end

  # must scope its news block to the project from the request, not list news
  # from all projects. The bug surfaced because find_dashboard assigned
  # content_project from the return value of find_project_by_project_id, which
  # other plugins may override to no longer return the project. content_project
  # must be read from @project (the side effect).
  def test_update_layout_setting_scopes_news_block_to_request_project
    @request.session[:user_id] = 1
    @request.headers['Accept'] = 'text/html'
    @request.headers['X-Requested-With'] = 'XMLHttpRequest'

    dashboard = dashboards :project_news_default

    post :update_layout_setting,
         params: { id: dashboard.id,
                   project_id: 'ecookbook',
                   settings: { 'news' => { 'max_entries' => '10' } } }

    assert_response :success
    assert_includes response.body, 'eCookbook first release'
    assert_not_includes response.body, 'News on a private project'
  end

  # A dashboard bound to a project has to scope its blocks to that project
  # after saving block settings, as it does on the project overview page.
  def test_update_layout_setting_scopes_news_block_of_project_bound_dashboard
    @request.session[:user_id] = 1
    @request.headers['Accept'] = 'text/html'
    @request.headers['X-Requested-With'] = 'XMLHttpRequest'

    dashboard = dashboards :private_project

    post :update_layout_setting,
         params: { id: dashboard.id,
                   project_id: 'ecookbook',
                   settings: { 'news' => { 'max_entries' => '10' } } }

    assert_response :success
    assert_includes response.body, 'eCookbook first release'
    assert_not_includes response.body, 'News on a private project'
  end

  def test_update_layout_setting_scopes_news_block_via_content_project_id_param
    @request.session[:user_id] = 1
    @request.headers['Accept'] = 'text/html'
    @request.headers['X-Requested-With'] = 'XMLHttpRequest'

    dashboard = dashboards :project_news_default

    post :update_layout_setting,
         params: { id: dashboard.id,
                   dashboard: { content_project_id: 1 },
                   settings: { 'news' => { 'max_entries' => '10' } } }

    assert_response :success
    assert_includes response.body, 'eCookbook first release'
    assert_not_includes response.body, 'News on a private project'
  end

  private

  # Saves settings of a feed block with a stored url, returns its dashboard
  def post_feed_settings(settings)
    @request.session[:user_id] = 2
    @request.headers['Accept'] = 'text/html'
    @request.headers['X-Requested-With'] = 'XMLHttpRequest'
    dashboard = Dashboard.create! name: 'Feed', dashboard_type: DashboardContentWelcome::TYPE_NAME,
                                  author: users(:users_002), layout: { 'left' => %w[feed] },
                                  layout_settings: { 'feed' => { url: 'https://example.org/stored' } }

    post :update_layout_setting,
         params: { id: dashboard.id,
                   settings: { 'feed' => { 'url' => 'https://example.org/feed' }.merge(settings) } }
    dashboard
  end
end
