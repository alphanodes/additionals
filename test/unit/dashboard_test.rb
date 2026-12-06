# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

# Exposes a block with a settings filter. Dashboard constantizes
# `DashboardContent#{dashboard_type.chomp('Dashboard')}`, so the class lives at
# the top level and its name follows TYPE_NAME.
class DashboardContentFilterStub < DashboardContent
  TYPE_NAME = 'FilterStubDashboard'

  FILTERED_BLOCK = Class.new DashboardBlocks::Base do
    block_id 'filtered'
    label { 'Filtered' }
    max_occurs 2
    settings_filter ->(settings, _dashboard) { settings.except :secret }
  end

  def blocks
    { 'filtered' => FILTERED_BLOCK.new(self) }
  end
end

# A dashboard type with a page of its own that no user may use
class DashboardContentRestrictedStub < DashboardContent
  TYPE_NAME = 'RestrictedStubDashboard'

  def self.blocks_accessible?(_user) = false
end

# A dashboard type whose page always shows its sidebar
class DashboardContentSidebarStub < DashboardContent
  TYPE_NAME = 'SidebarStubDashboard'

  def self.sidebar_always_shown? = true
end

# A dashboard type without visibility by roles, e.g. for admins only
class DashboardContentNoRolesStub < DashboardContent
  TYPE_NAME = 'NoRolesStubDashboard'

  def self.role_visibility? = false
end

class DashboardTest < Additionals::TestCase
  def setup
    prepare_tests
    User.current = users :users_002
  end

  def test_update_block_settings_applies_settings_filter
    dashboard = Dashboard.new name: 'Filter', dashboard_type: DashboardContentFilterStub::TYPE_NAME, author_id: 2
    dashboard.update_block_settings 'filtered__1', 'title' => 'Mine', 'secret' => 'x'

    assert_equal({ title: 'Mine' }, dashboard.layout_settings('filtered__1'))
  end

  def test_update_block_settings_without_settings_filter_keeps_all_settings
    dashboard = Dashboard.new name: 'Filter', dashboard_type: DashboardContentFilterStub::TYPE_NAME, author_id: 2
    dashboard.update_block_settings 'other', 'title' => 'Mine', 'secret' => 'x'

    assert_equal({ title: 'Mine', secret: 'x' }, dashboard.layout_settings('other'))
  end

  # Lists, the API and copies leave out a restricted type as visible? does
  def test_dashboards_of_a_restricted_type_are_not_visible
    dashboard = dashboards :public_welcome
    Dashboard.where(id: dashboard.id).update_all dashboard_type: DashboardContentRestrictedStub::TYPE_NAME

    assert_equal [false, false], [Dashboard.visible.exists?(dashboard.id), dashboard.reload.visible?]
  end

  def test_create_welcome_dashboard
    dashboard = Dashboard.new name: 'my welcome dashboard',
                              dashboard_type: DashboardContentWelcome::TYPE_NAME,
                              author_id: 2

    assert_save dashboard
  end

  def test_create_project_dashboard
    dashboard = Dashboard.new name: 'my project dashboard',
                              dashboard_type: DashboardContentProject::TYPE_NAME,
                              project: Project.find(1),
                              author_id: 2

    assert_save dashboard
  end

  def test_do_not_create_dashboard_for_role_without_roles
    dashboard = Dashboard.new name: 'dashboard for roles',
                              dashboard_type: DashboardContentWelcome::TYPE_NAME,
                              author_id: 2,
                              visibility: Dashboard::VISIBILITY_ROLES

    assert_not dashboard.valid?
  end

  def test_create_dashboard_with_roles
    dashboard = Dashboard.new name: 'dashboard for roles',
                              dashboard_type: DashboardContentWelcome::TYPE_NAME,
                              author_id: 2,
                              visibility: Dashboard::VISIBILITY_ROLES,
                              roles: Role.where(id: [1, 3]).to_a

    assert_save dashboard
    dashboard.reload

    assert_equal [1, 3], dashboard.role_ids.sort
  end

  def test_create_dashboard_with_unused_role_should_visible_for_author
    used_role = Role.generate!
    dashboard = Dashboard.new name: 'dashboard for unused role',
                              dashboard_type: DashboardContentWelcome::TYPE_NAME,
                              author_id: 2,
                              visibility: Dashboard::VISIBILITY_ROLES,
                              roles: [used_role]

    assert_save dashboard
    dashboard.reload

    assert_equal [used_role.id], dashboard.role_ids
    assert dashboard.visible?
  end

  def test_system_default_welcome_should_exist
    assert_equal 1, Dashboard.welcome_only.where(system_default: true).count
  end

  def test_system_default_project_should_exist
    assert_equal 1, Dashboard.project_only.where(system_default: true,
                                                 project_id: nil).count
  end

  def test_change_system_default_welcome_without_set_system_default
    dashboard = Dashboard.new dashboard_type: DashboardContentWelcome::TYPE_NAME,
                              name: 'WelcomeTest',
                              system_default: true,
                              author: User.current,
                              visibility: 2

    assert_save dashboard

    assert dashboard.system_default
    assert_equal 2, dashboard.visibility
  end

  def test_change_system_default_project_without_set_system_default
    dashboard = Dashboard.new dashboard_type: DashboardContentProject::TYPE_NAME,
                              name: 'ProjectTest',
                              system_default: true,
                              author: User.current,
                              visibility: 2

    assert dashboard.valid?

    assert_save dashboard

    assert dashboard.system_default
    assert_equal 2, dashboard.visibility
  end

  def test_system_default_welcome_allowed_only_once
    assert Dashboard.create!(dashboard_type: DashboardContentWelcome::TYPE_NAME,
                             name: 'WelcomeTest',
                             system_default: true,
                             author: User.current,
                             visibility: 2)

    assert_equal 1, Dashboard.welcome_only.where(system_default: true).count
  end

  def test_system_default_project_allowed_only_once
    assert Dashboard.create!(dashboard_type: DashboardContentProject::TYPE_NAME,
                             name: 'ProjectTest',
                             system_default: true,
                             project_id: nil,
                             author: User.current,
                             visibility: 2)

    assert_equal 1, Dashboard.project_only.where(system_default: true,
                                                 project_id: nil).count
  end

  def test_system_default_welcome_requires_public_visibility
    dashboard = Dashboard.create!(dashboard_type: DashboardContentWelcome::TYPE_NAME,
                                  name: 'WelcomeTest public',
                                  system_default: true,
                                  author: User.current,
                                  visibility: 2)

    assert dashboard.valid?

    dashboard.visibility = 0

    assert_not dashboard.valid?
  end

  def test_system_default_project_requires_public_visibility
    dashboard = Dashboard.new(dashboard_type: DashboardContentProject::TYPE_NAME,
                              name: 'ProjectTest public',
                              system_default: true,
                              project_id: nil,
                              author: User.current,
                              visibility: 2)

    assert dashboard.valid?

    dashboard.visibility = 0

    assert_not dashboard.valid?
  end

  def test_system_default_welcome_should_not_be_deletable
    assert_raise Exception do
      Dashboard.welcome_only
               .where(system_default: true)
               .destroy_all
    end
  end

  def test_system_default_project_should_not_be_deletable
    assert_raise Exception do
      Dashboard.project_only
               .where(system_default: true)
               .includes([:dashboard_roles])
               .destroy_all
    end
  end

  def test_locked_dashboard_should_not_be_deletable
    dashboard = dashboards :system_default_defined_project

    assert_raise Exception do
      dashboard.destroy
    end
  end

  def test_unknown_dashboard_type_is_invalid
    dashboard = Dashboard.new dashboard_type: 'DashboardContentWelcome', name: 'Unknown type', author: users(:users_001)

    assert_not dashboard.valid?
  end

  def test_dashboard_type_has_to_be_a_dashboard_content
    dashboard = Dashboard.new dashboard_type: 'UserDashboard', name: 'No content', author: users(:users_001)

    assert_not dashboard.valid?
  end

  def test_layout_editable_for_editor_of_unlocked_dashboard
    assert dashboards(:private_welcome).layout_editable?(users(:users_001))
  end

  def test_layout_not_editable_on_locked_dashboard
    assert_not dashboards(:system_default_welcome).layout_editable?(users(:users_001))
  end

  def test_private_dashboard_of_other_user_not_visible_for_admin
    assert_not dashboards(:private_welcome2).visible?(users(:users_001))
  end

  def test_private_dashboard_of_other_user_not_editable_for_admin
    assert_not dashboards(:private_welcome2).editable?(users(:users_001))
  end

  def test_public_dashboard_of_other_user_editable_for_admin
    dashboard = dashboards :private_welcome2
    dashboard.update_columns visibility: Dashboard::VISIBILITY_PUBLIC

    assert dashboard.editable?(users(:users_001))
  end

  def test_layout_not_editable_without_edit_permission
    assert_not dashboards(:public_welcome).layout_editable?(users(:users_002))
  end

  # When an editable user (admin) tries to delete a system-default dashboard,
  # the error message must clearly identify the system-default protection.
  # The global project default dashboard is normally locked, so we bypass the
  # lock to reach the check_destroy_system_default path.
  def test_destroy_system_default_dashboard_reports_system_default
    User.current = User.find 1
    dashboard = dashboards :system_default_project
    dashboard.update_columns locked: false

    error = assert_raise RuntimeError do
      dashboard.destroy
    end
    assert_match(/system default/, error.message)
  end

  # When a non-author / non-admin tries to delete a dashboard that is not a
  # system default, the error message must say "no permission" rather than
  # the misleading "which is system default".
  def test_destroy_dashboard_without_permission_reports_permission
    dashboard = dashboards :private_project

    assert_not dashboard.system_default
    error = assert_raise RuntimeError do
      dashboard.destroy
    end
    assert_match(/no permission/, error.message)
    assert_no_match(/system default/, error.message)
  end

  def test_dashboard_with_unique_name_scope
    dashboard = Dashboard.new(dashboard_type: DashboardContentProject::TYPE_NAME,
                              author_id: 2,
                              visibility: 2)

    dashboard.name = 'Only for user 2'

    assert dashboard.valid?

    dashboard.project_id = 1
    dashboard.name = 'Private project for user 2'

    assert_not dashboard.valid?
    dashboard.name = 'Only for me - new'

    assert dashboard.valid?

    dashboard.name = 'Only for me - new'
    dashboard.project_id = 2

    assert dashboard.valid?
  end

  # A name is unique among the dashboards of its type, not among those of the welcome page
  def test_dashboard_name_is_unique_within_its_type
    new_dashboard = ->(name) { Dashboard.new name:, dashboard_type: DashboardContentFilterStub::TYPE_NAME, author_id: 2 }
    new_dashboard.call('Filter dashboard').save!

    assert_predicate new_dashboard.call(dashboards(:system_default_welcome).name), :valid?
    assert_not_predicate new_dashboard.call('Filter dashboard'), :valid?
  end

  # A dashboard of a project collides with a project dashboard of all projects
  def test_project_dashboard_name_is_unique_with_dashboards_of_all_projects
    dashboard = Dashboard.new name: dashboards(:system_default_project).name, project_id: 1, author_id: 2,
                              dashboard_type: DashboardContentProject::TYPE_NAME

    assert_not_predicate dashboard, :valid?
  end

  def test_name_is_exposed_for_other_than_the_default_or_when_always_exposed
    always = dashboards(:system_default_welcome).dup.tap { |dashboard| dashboard.always_expose = true }

    assert_equal [false, true, true],
                 [dashboards(:system_default_welcome), dashboards(:public_welcome), always].map(&:name_exposed?)
  end

  def test_sidebar_is_shown_as_set_unless_the_type_always_shows_it
    always = Dashboard.new dashboard_type: DashboardContentSidebarStub::TYPE_NAME, enable_sidebar: false

    assert_equal [false, true, true],
                 [dashboards(:system_default_welcome), dashboards(:system_default_project), always].map(&:sidebar_shown?)
  end

  def test_visibility_by_roles_only_for_types_that_offer_it
    with_roles = lambda do |type|
      Dashboard.new name: 'Roles', dashboard_type: type, author_id: 1, visibility: Dashboard::VISIBILITY_ROLES,
                    roles: [roles(:roles_001)]
    end

    assert_predicate with_roles.call(DashboardContentWelcome::TYPE_NAME), :valid?
    assert_not_predicate with_roles.call(DashboardContentNoRolesStub::TYPE_NAME), :valid?
  end

  def test_dashboard_welcome_scope
    assert_equal 5, Dashboard.visible.welcome_only.count
  end

  def test_dashboard_project_scope
    assert_equal 5, Dashboard.visible.project_only.count
  end

  def test_destroy_dashboard_without_roles
    dashboard = dashboards :private_welcome2

    assert dashboard.roles.none?
    assert dashboard.deletable?(users(:users_002))
    assert_difference 'Dashboard.count', -1 do
      assert dashboard.destroy
    end
  end

  def test_create_dashboard_roles_relation
    dashboard = dashboards :welcome_for_roles

    assert_equal 2, dashboard.roles.count

    relation = DashboardRole.new role_id: 3, dashboard_id: dashboard.id

    assert_save relation

    dashboard.reload

    assert_equal 3, dashboard.roles.count
  end

  def test_create_dashboard_roles_relation_with_autosave
    dashboard = dashboards :welcome_for_roles

    assert_equal 2, dashboard.roles.count

    dashboard.roles << Role.generate!

    assert_save dashboard
    dashboard.reload

    assert_equal 3, dashboard.roles.count
  end

  def test_destroy_dashboard_with_roles
    User.current = users :users_001

    # change system default
    dashboard2 = dashboards :public_welcome
    dashboard2.system_default = true

    assert_save dashboard2

    dashboard = dashboards :welcome_for_roles
    dashboard.reload

    assert dashboard.roles.any?
    assert dashboard.deletable?(users(:users_001))
    assert_difference 'Dashboard.count', -1 do
      assert_difference 'DashboardRole.count', -2 do
        assert_no_difference 'Role.count' do
          assert dashboard.destroy
        end
      end
    end
  end

  def test_disable_welcome_system_default_on_system_default_dashboard_should_not_possible
    dashboard = dashboards :system_default_welcome

    assert dashboard.system_default

    dashboard.system_default = false
    assert_raise Dashboard::SystemDefaultChangeException do
      dashboard.save!
    end
  end

  def test_disable_project_system_default_on_system_default_dashboard_should_not_possible
    dashboard = dashboards :system_default_project

    dashboard.system_default = false
    assert_raise Dashboard::SystemDefaultChangeException do
      dashboard.save!
    end
  end

  def test_project_system_default_should_not_assignable_with_project_id
    dashboard = dashboards :system_default_project

    dashboard.project_id = 1
    assert_raise Dashboard::ProjectSystemDefaultChangeException do
      dashboard.save!
    end
  end

  def test_project_id_should_changeable_on_non_system_default
    dashboard = dashboards :private_project_default

    dashboard.project_id = 1

    assert_save dashboard
  end

  def test_dashboard_name_should_strip_spaces
    dashboard = dashboards :system_default_welcome
    dashboard.name = ' new name '

    assert_save dashboard

    dashboard.reload

    assert_equal 'new name', dashboard.name
  end

  def test_default_dashboard_in_project
    project = projects :projects_001
    dashboard = Dashboard.default DashboardContentProject::TYPE_NAME, project

    assert dashboard.system_default
    assert_nil dashboard.project_id
  end

  def test_default_dashboard_in_project_with_existing_project_system_dashboard
    project = projects :projects_002
    dashboard = Dashboard.default DashboardContentProject::TYPE_NAME, project

    assert dashboard.system_default
    assert_equal project.id, dashboard.project_id
  end

  def test_copy_from_should_copy_attributes
    source = dashboards :private_welcome2
    source.update! layout: { left: %w[welcome text], right: %w[news] },
                   enable_sidebar: true,
                   description: 'Test description'
    source.update_block_settings 'text', title: 'My Text Block', text: 'Hello'

    dashboard = Dashboard.new
    dashboard.copy_from source

    assert_equal source.dashboard_type, dashboard.dashboard_type
    assert_equal source.description, dashboard.description
    assert_equal source.enable_sidebar, dashboard.enable_sidebar
    assert_equal source.visibility, dashboard.visibility
    # source is a welcome dashboard without project, so project_id is nil
    assert_nil dashboard.project_id
    assert_equal source.layout, dashboard.layout
    assert_equal source.layout_settings, dashboard.layout_settings

    # Should NOT copy these
    assert_nil dashboard.id
    assert_nil dashboard.name
    assert_nil dashboard.author_id
    assert_not dashboard.system_default
    assert_not dashboard.locked
  end

  def test_copy_from_with_id_should_find_dashboard
    source = dashboards :private_welcome2

    dashboard = Dashboard.new
    dashboard.copy_from source.id

    assert_equal source.dashboard_type, dashboard.dashboard_type
  end

  def test_copy_from_with_nil_should_do_nothing
    dashboard = Dashboard.new
    original_type = dashboard.dashboard_type
    dashboard.copy_from nil

    # Should remain unchanged (nil or empty string depending on DB default)
    assert_equal original_type, dashboard.dashboard_type
  end

  def test_copy_from_should_copy_role_ids_when_visibility_roles
    source = dashboards :private_welcome2
    source.update! visibility: Dashboard::VISIBILITY_ROLES,
                   role_ids: [1, 2]

    dashboard = Dashboard.new
    dashboard.copy_from source

    assert_equal Dashboard::VISIBILITY_ROLES, dashboard.visibility
    assert_equal [1, 2], dashboard.role_ids.sort
  end

  def test_copy_from_with_invalid_id_should_do_nothing
    dashboard = Dashboard.new
    original_type = dashboard.dashboard_type
    dashboard.copy_from 999_999

    # Should remain unchanged
    assert_equal original_type, dashboard.dashboard_type
  end

  def test_copy_from_should_return_self
    source = dashboards :private_welcome2
    dashboard = Dashboard.new

    result = dashboard.copy_from source

    assert_same dashboard, result
  end
end
