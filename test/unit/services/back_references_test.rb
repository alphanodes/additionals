# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

# No page of additionals or Redmine shows back references, so version fields of
# issues stand in for the fields of a plugin.
class BackReferencesTest < Additionals::TestCase
  include Additionals::BackReferencesTestHelper

  def setup
    prepare_tests
    User.current = users :users_002
    @version = versions :versions_002
    @field = IssueCustomField.create! name: 'Found in', field_format: 'version', is_for_all: true, is_filter: true,
                                      visible: true, trackers: Tracker.all, show_back_references: '1'
  end

  def test_counts_closed_entries_too_and_links_the_same_list
    use_in issues(:issues_002), issues(:issues_008)

    reference = references.first
    query = IssueQuery.new name: '_'
    query.build_from_params reference.list_params.with_indifferent_access

    assert_equal ['Found in', 2], [reference.label, reference.count]
    assert_equal [2, 8], query.issue_ids.sort
  end

  def test_label_of_the_field_replaces_its_name
    @field.update! back_references_label: 'Findings'
    use_in issues(:issues_002)

    assert_equal ['Findings'], references.map(&:label)
  end

  def test_nothing_for_an_unused_record
    assert_empty references
  end

  def test_nothing_for_a_new_record
    use_in issues(:issues_002)
    @version = Version.new

    assert_empty references
  end

  def test_nothing_without_the_option
    use_in issues(:issues_002)
    @field.update! show_back_references: '0'

    assert_empty references
  end

  def test_counts_without_a_list_if_the_field_is_no_filter
    use_in issues(:issues_002), issues(:issues_008)
    @field.update! is_filter: false
    reference = references.first

    assert_equal ['Found in', 2], [reference.label, reference.count]
    assert_nil reference.url
  end

  def test_leaves_out_what_the_user_may_not_see
    use_in issues(:issues_002)
    issues(:issues_002).update_columns is_private: true, author_id: 1, assigned_to_id: nil
    User.current = users :users_009

    assert_empty_with_and_without_filter
  end

  def test_leaves_out_a_field_the_user_may_not_see
    use_in issues(:issues_002)
    @field.update! visible: false, role_ids: [3]

    assert_empty_with_and_without_filter
  end

  def test_counts_only_projects_whose_role_may_see_the_field
    use_in issues(:issues_001), issues(:issues_004)
    # users_002 is manager in the project of the first issue, but not in the one of the second
    @field.update! visible: false, role_ids: [1], is_filter: false

    assert_equal [1], references.map(&:count)
  end

  def test_nothing_while_the_module_of_the_entries_is_disabled
    use_in issues(:issues_002)

    with_plugin_settings 'additionals', disabled_modules: ['issue_tracking'] do
      assert_empty references
    end
  end

  def test_ignores_a_field_left_behind_by_a_removed_plugin
    leftover = IssueCustomField.create! name: 'Leftover', field_format: 'version', is_filter: true
    CustomField.where(id: leftover.id).update_all type: 'RemovedPluginCustomField'

    assert_empty references
  end

  private

  def assert_empty_with_and_without_filter
    [true, false].each do |is_filter|
      @field.update! is_filter: is_filter

      assert_empty references, "is_filter: #{is_filter}"
    end
  end

  def references
    with_back_references_for('version') { Additionals::BackReferences.for @version }
  end

  def use_in(*issues)
    issues.each { |issue| CustomValue.create! custom_field: @field, customized: issue, value: @version.id.to_s }
  end
end
