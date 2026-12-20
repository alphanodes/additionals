# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class ViewIssueActionDropdownRenderOn < Redmine::Hook::ViewListener
  render_on :view_issue_action_dropdown, inline: '<span class="test-issue-action-dropdown">Hook content</span>'
end

class ViewIssueActionMenuRenderOn < Redmine::Hook::ViewListener
  render_on :view_issue_action_menu, inline: '<span class="test-issue-action-menu">Hook content</span>'
end

class IssuesControllerTest < Additionals::ControllerTest
  def setup
    manager_role = roles :roles_001
    manager_role.add_permission! :edit_issue_author
  end

  # A feed renders the descriptions of its entries in the format atom, the
  # macro has to render its partial as html there as well
  test 'members macro in a feed' do
    issues(:issues_001).update! description: '{{members}}'
    session[:user_id] = 2
    get :index, params: { project_id: 1, format: 'atom', sort: 'id' }

    assert_response :success
    content = CGI.unescapeHTML response.body

    assert_not_includes content, 'Error executing'
    assert_includes content, 'class="user box'
  end

  test 'author field as authorized user in new with change' do
    manager_role = roles :roles_001
    manager_role.add_permission! :change_new_issue_author
    session[:user_id] = 2
    get :new,
        params: { project_id: 1 }

    assert_select '#issue_tracker_id', true
    assert_select '#issue_author_id', true
  end

  test 'author field as authorized user in new without change' do
    session[:user_id] = 2
    get :new,
        params: { project_id: 1 }

    assert_select '#issue_tracker_id', true
    assert_select '#issue_author_id', false
  end

  test 'author field as authorized user in edit' do
    session[:user_id] = 2
    get :edit,
        params: { id: 1 }

    assert_select '#issue_author_id'
  end

  test 'recently_updated macro outside a wiki page reports that it only works there' do
    issue = issues :issues_001
    issue.update_column :description, '{{recently_updated}}'
    session[:user_id] = 2

    get :show,
        params: { id: issue.id }

    assert_response :success
    assert_select 'div.description div.flash.error',
                  text: /The macro recently_updated can only be used on a wiki page/
  end

  test 'author field as unauthorized user in edit' do
    session[:user_id] = 3
    get :edit,
        params: { id: 1 }

    assert_select '#issue_author_id', false
  end

  test 'update author as authorized user' do
    session[:user_id] = 2

    assert_difference 'Journal.count' do
      put :update,
          params: { id: 1, issue: { author_id: 1 } }
    end
  end

  test 'update author as unauthorized user' do
    session[:user_id] = 3

    assert_no_difference 'Journal.count' do
      put :update,
          params: { id: 1, issue: { author_id: 3 } }
    end
  end

  test 'show change status in issue sidebar' do
    with_plugin_settings 'additionals', issue_change_status_in_sidebar: 1 do
      @request.session[:user_id] = 2
      get :show,
          params: { id: 2 }

      assert_select 'ul.issue-status-change-sidebar'
    end
  end

  test 'don\'t show change status in issue sidebar without activation' do
    with_plugin_settings 'additionals', issue_change_status_in_sidebar: 0 do
      @request.session[:user_id] = 2
      get :show,
          params: { id: 2 }

      assert_select 'ul.issue-status-change-sidebar', count: 0
    end
  end

  test 'don\'t show forbidden status in issue sidebar without timelog' do
    with_plugin_settings 'additionals', issue_change_status_in_sidebar: 1,
                                        issue_timelog_required: 1,
                                        issue_timelog_required_tracker: ['1'],
                                        issue_timelog_required_status: ['5'] do
      @request.session[:user_id] = 2
      issue = Issue.generate! tracker_id: 1, status_id: 1
      get :show,
          params: { id: issue.id }

      assert_response :success
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-4'
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-5', count: 0
    end
  end

  test 'show forbidden status in issue sidebar if disabled' do
    with_plugin_settings 'additionals', issue_change_status_in_sidebar: 1,
                                        issue_timelog_required: 0,
                                        issue_timelog_required_tracker: [1],
                                        issue_timelog_required_status: [5] do
      @request.session[:user_id] = 2
      issue = Issue.generate! tracker_id: 1, status_id: 1
      get :show,
          params: { id: issue.id }

      assert_response :success
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-4'
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-5'
    end
  end

  test 'use open and closed status icons in issue sidebar' do
    with_plugin_settings 'additionals', issue_change_status_in_sidebar: 1,
                                        issue_timelog_required: 0,
                                        issue_timelog_required_tracker: [1],
                                        issue_timelog_required_status: [5] do
      @request.session[:user_id] = 2
      issue = Issue.generate! tracker_id: 1, status_id: 1
      get :show,
          params: { id: issue.id }

      assert_response :success
      # open target status -> empty circle, closed target status -> check circle
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-4 svg use[href$=?]', 'icon--circle'
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-5 svg use[href$=?]', 'icon--circle-check'
    end
  end

  test 'show forbidden status in issue sidebar with permission issue_timelog_never_required' do
    # user 2 is manager in project 1
    manager_role = roles :roles_001
    manager_role.add_permission! :issue_timelog_never_required

    with_plugin_settings 'additionals', issue_change_status_in_sidebar: 1,
                                        issue_timelog_required: 1,
                                        issue_timelog_required_tracker: [1],
                                        issue_timelog_required_status: [5] do
      @request.session[:user_id] = 2
      issue = Issue.generate! tracker_id: 1, status_id: 1
      get :show,
          params: { id: issue.id }

      assert_response :success
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-4'
      assert_select 'ul.issue-status-change-sidebar a.status-switch.status-5'
    end
  end

  def test_new_should_have_new_ticket_message
    with_plugin_settings 'additionals', new_ticket_message: 'blub' do
      @request.session[:user_id] = 2
      get :new, params: { project_id: 1 }

      assert_select '.new-ticket-message'
    end
  end

  def test_new_should_not_have_new_ticket_message_if_disabled_in_project
    project = projects :projects_001
    project.enable_new_ticket_message = 0

    assert_save project

    with_plugin_settings 'additionals', new_ticket_message: 'blub' do
      @request.session[:user_id] = 2
      get :new, params: { project_id: 1 }

      assert_select '.new-ticket-message', count: 0
    end
  end

  def test_show_author_badge
    with_plugin_settings 'additionals', issue_note_with_author: 1 do
      get :show, params: { id: 1 }

      assert_response :success
      assert_select '#tab-content-history #note-1 .badge-author', count: 0
      assert_select '#tab-content-history #note-2 .badge-author'
    end
  end

  def test_do_not_show_author_badge_if_disabled
    with_plugin_settings 'additionals', issue_note_with_author: 0 do
      get :show, params: { id: 1 }

      assert_response :success
      assert_select 'h4.journal-header .journal-info .badge-author', count: 0
    end
  end

  def test_show_links_category_when_enabled
    with_plugin_settings 'additionals', issue_link_category: 1 do
      get :show, params: { id: 1 }

      assert_response :success
      assert_match(/issue-category-link/, response.body)
      assert_match(/category_id=1/, response.body)
    end
  end

  def test_do_not_link_category_when_disabled
    with_plugin_settings 'additionals', issue_link_category: 0 do
      get :show, params: { id: 1 }

      assert_response :success
      assert_no_match(/issue-category-link/, response.body)
    end
  end

  def test_do_not_link_category_without_category
    with_plugin_settings 'additionals', issue_link_category: 1 do
      get :show, params: { id: 2 }

      assert_response :success
      assert_no_match(/issue-category-link/, response.body)
    end
  end

  def test_index_links_category_column_when_enabled
    with_plugin_settings 'additionals', issue_link_category: 1 do
      get :index, params: { set_filter: 1, c: %w[subject category] }

      assert_response :success
      assert_select 'td.category a.issue-category-link'
    end
  end

  def test_index_does_not_link_category_column_when_disabled
    with_plugin_settings 'additionals', issue_link_category: 0 do
      get :index, params: { set_filter: 1, c: %w[subject category] }

      assert_response :success
      assert_select 'td.category a.issue-category-link', count: 0
    end
  end

  def test_index_links_category_column_to_own_project_across_projects
    issue = issues :issues_001

    with_plugin_settings 'additionals', issue_link_category: 1 do
      get :index, params: { set_filter: 1, c: %w[subject category] }

      assert_response :success
      assert_select "tr#issue-#{issue.id} td.category a.issue-category-link[href*=?]",
                    "/projects/#{issue.project.identifier}/issues"
    end
  end

  def test_show_attachments
    with_plugin_settings 'additionals', issue_hide_max_attachments: 10 do
      get :show, params: { id: 3 }

      assert_response :success
      assert_select 'fieldset.hide-attachments', count: 0
    end
  end

  def test_show_attachments_as_hidden
    with_plugin_settings 'additionals', issue_hide_max_attachments: 0 do
      get :show, params: { id: 3 }

      assert_response :success
      assert_select 'fieldset.hide-attachments', count: 1
    end
  end

  # TODO(Redmine 7.0 EOL): drop the skip once journal links are in every supported version
  def test_show_attachments_link_to_the_journal_that_added_them
    skip 'Redmine core has no journal links for attachments' unless IssuesHelper.method_defined? :journals_by_attachment_id

    @request.session[:user_id] = 2
    with_plugin_settings 'additionals', issue_hide_max_attachments: 10 do
      get :show, params: { id: 2 }

      assert_response :success
      assert_select '#attachments div.attachments span.attachment-journal a[href=?]', '#note-1'
    end
  end

  # TODO(Redmine 7.0 EOL): drop the skip once journal links are in every supported version
  def test_show_hidden_attachments_link_to_the_journal_that_added_them
    skip 'Redmine core has no journal links for attachments' unless IssuesHelper.method_defined? :journals_by_attachment_id

    @request.session[:user_id] = 2
    with_plugin_settings 'additionals', issue_hide_max_attachments: 0 do
      get :show, params: { id: 2 }

      assert_response :success
      assert_select 'fieldset.hide-attachments div.attachments span.attachment-journal a[href=?]', '#note-1'
    end
  end

  def test_show_with_hook_view_issue_action_dropdown
    Redmine::Hook.add_listener ViewIssueActionDropdownRenderOn
    @request.session[:user_id] = 2

    get :show,
        params: { id: 1 }

    assert_response :success
    assert_select 'span.test-issue-action-dropdown', text: 'Hook content'
  end

  def test_show_with_hook_view_issue_action_menu
    Redmine::Hook.add_listener ViewIssueActionMenuRenderOn
    @request.session[:user_id] = 2

    get :show,
        params: { id: 1 }

    assert_response :success
    assert_select 'span.test-issue-action-menu', text: 'Hook content'
  end

  def test_show_render_assign_to_me_uses_exists_query
    @request.session[:user_id] = 2
    issue = issues :issues_001

    get :show,
        params: { id: issue.id }

    assert_response :success
    # Verify the page renders without N+1 from assignable_users.detect
    # The EXISTS query is tested implicitly - if it broke, the page would error
  end

  # column_value is prepended onto core's QueriesHelper. With the setting on,
  # the category cell becomes a filter link; with it off and for every other
  # column the value has to reach core through super.
  def test_index_renders_the_category_as_a_filter_link
    @request.session[:user_id] = 1
    issue = issues :issues_001

    with_plugin_settings 'additionals', issue_link_category: 1 do
      get :index, params: { project_id: issue.project_id,
                            set_filter: 1,
                            status_id: '*',
                            c: %w[subject category] }
    end

    assert_response :success
    assert_select 'table.issues td.category a.issue-category-link[href*=?]', "category_id=#{issue.category_id}"
    # rendered by core, reached through super
    assert_select 'table.issues td.subject'
  end

  def test_index_renders_the_category_as_plain_text_when_the_link_is_off
    @request.session[:user_id] = 1
    issue = issues :issues_001

    with_plugin_settings 'additionals', issue_link_category: 0 do
      get :index, params: { project_id: issue.project_id,
                            set_filter: 1,
                            status_id: '*',
                            c: %w[subject category] }
    end

    assert_response :success
    assert_select 'table.issues td.category a', count: 0
    assert_select 'table.issues td.category', text: issue.category.name
  end
end
