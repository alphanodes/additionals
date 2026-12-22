# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

class VisibleModulesTest < Additionals::TestCase
  MODULES = %w[issue_tracking time_tracking gantt calendar news wiki repository boards documents files].freeze

  def setup
    prepare_tests
    Additionals::VisibleModules.clear_cache
  end

  def teardown
    Additionals::VisibleModules.clear_cache
    User.current = nil
  end

  # Same answer as the query per module it replaces
  def test_same_answer_as_query_per_module
    each_scenario do |label|
      each_user do |user|
        MODULES.each do |name|
          expected = EnabledModule.exists? project: Project.visible(user), name: name

          assert_equal expected, Additionals.visible_module?(name, user:), "#{label}, #{user.login.presence || 'anonymous'}, #{name}"
        end
      end
    end
  end

  def test_one_query_for_all_modules_of_a_user
    user = users :users_002

    count = count_sql_queries matching: /enabled_modules/ do
      MODULES.each { |name| Additionals.visible_module? name, user: }
    end

    assert_equal 1, count
  end

  # User.current changes within a request, e.g. for mails to other users
  def test_answer_per_user
    projects(:projects_005).enabled_module_names = %w[gantt]
    Project.where.not(id: 5).find_each { |project| project.enabled_module_names = %w[issue_tracking] }

    assert Additionals.visible_module?(:gantt, user: users(:users_002)), 'member of the private project'
    assert_not Additionals.visible_module?(:gantt, user: User.anonymous), 'anonymous'
  end

  def test_answer_kept_for_the_request_until_cleared
    user = users :users_002

    assert Additionals.visible_module?(:issue_tracking, user:)

    EnabledModule.where(name: 'issue_tracking').delete_all

    assert Additionals.visible_module?(:issue_tracking, user:), 'kept'

    Additionals::VisibleModules.clear_cache

    assert_not Additionals.visible_module?(:issue_tracking, user:), 'cleared'
  end

  # The core entries keep their answer, so a change of core shows up here
  def test_core_menu_conditions_answer_as_before
    menu = Redmine::MenuManager.items :application_menu
    core = Additionals::VisibleModules.core_conditions

    # a plugin may replace a core entry, e.g. a gantt plugin the gantt entry
    present = Additionals::VisibleModules::CORE_APPLICATION_MENU.keys.select { |name| menu.children.any? { |node| node.name == name } }

    assert_equal present.sort, core.keys.sort
    assert_includes core.keys, :issues

    each_scenario do |label|
      each_user do |user|
        User.current = user
        core.each do |name, core_condition|
          condition = menu.children.detect { |node| node.name == name }.condition

          assert_equal core_condition.call, condition.call, "#{label}, #{user.login.presence || 'anonymous'}, #{name}"
        end
      end
    end
  end

  def test_core_menu_conditions_need_one_query
    User.current = users :users_002
    menu = Redmine::MenuManager.items :application_menu
    names = Additionals::VisibleModules::CORE_APPLICATION_MENU.keys

    count = count_sql_queries matching: /enabled_modules/ do
      menu.children.select { |node| names.include? node.name }.each { |node| node.condition.call }
    end

    assert_equal 1, count
  end

  def test_apply_twice_keeps_core_conditions
    core = Additionals::VisibleModules.core_conditions.dup
    Additionals::VisibleModules.apply_to_core_menu!

    assert_equal core, Additionals::VisibleModules.core_conditions
  end

  # A condition a plugin set for a core entry is not replaced
  def test_keeps_condition_of_a_plugin
    item = Redmine::MenuManager.items(:application_menu).children.detect { |node| node.name == :news }
    replaced = item.condition
    plugin_condition = proc { true }
    item.instance_variable_set :@condition, plugin_condition
    Additionals::VisibleModules.apply_to_core_menu!

    assert_same plugin_condition, item.condition
  ensure
    item&.instance_variable_set :@condition, replaced
  end

  private

  # Fresh records for each scenario: a user keeps its roles once loaded
  def each_user(&)
    [*User.where(id: [1, 2, 3, 4]).order(:id), User.anonymous].each(&)
  end

  # Fixtures as they are, a module only in the private project, an archived
  # project with all modules and a role without the permissions
  def each_scenario
    yield 'fixtures'

    projects(:projects_005).enabled_module_names = MODULES
    Project.where.not(id: 5).find_each { |project| project.enabled_module_names = %w[issue_tracking] }
    Additionals::VisibleModules.clear_cache
    yield 'only in private project'

    projects(:projects_001).update_column :status, Project::STATUS_ARCHIVED
    projects(:projects_001).enabled_module_names = MODULES
    Additionals::VisibleModules.clear_cache
    yield 'archived project'

    permissions = Additionals::VisibleModules::CORE_APPLICATION_MENU.values.map(&:first)
    Role.find_each { |role| role.remove_permission!(*permissions) }
    Additionals::VisibleModules.clear_cache
    yield 'no permissions'
  end
end
