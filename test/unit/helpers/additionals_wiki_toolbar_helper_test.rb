# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

# The textarea helpers of the wiki toolbar of Redmine 7.1 (https://www.redmine.org/issues/43259),
# which additionals brings to Redmine 7.0: plugins use them on both versions.
class AdditionalsWikiToolbarHelperTest < Additionals::HelperTest
  def setup
    super
    User.current = users :users_002
    @redmine_view = build_redmine_view IssuesController
    @issue = issues :issues_001
  end

  # The menu of the macro button is a select field, also on a page without one
  def test_heads_for_wiki_formatter_loads_the_select_fields_for_the_macro_button
    redmine_view = build_redmine_view WikiController
    with_settings text_formatting: 'common_mark' do
      redmine_view.heads_for_wiki_formatter
    end

    assert_select_in redmine_view.content_for(:header_tags), 'script[src*=?]', 'tom-select'
  end

  # A plugin may bring a text formatter with a helper of its own
  # TODO(Redmine 7.0 EOL): drop the skip
  def test_macros_are_limited_for_a_formatter_of_another_plugin
    skip 'Redmine 7.0 has no macro button' unless defined?(Redmine::WikiToolbar) && Redmine::WikiToolbar.respond_to?(:macros)

    @redmine_view.singleton_class.include(Module.new { include Redmine::WikiToolbar::Helper })
    with_plugin_settings 'additionals', hidden_macros_in_toolbar: ['collapse'] do
      @redmine_view.heads_for_wiki_formatter
    end

    assert_not_includes Redmine::WikiToolbar.macros.pluck(:name), 'collapse'
  end

  def test_wiki_textarea_tag_renders_the_textarea_with_its_toolbar
    with_settings text_formatting: 'common_mark' do
      html = @redmine_view.wiki_textarea_tag 'notes', 'Some text', preview_url: '/preview/notes'

      assert_select_in html, 'textarea#notes.wiki-edit[name=notes]', text: 'Some text'
      assert_wiki_toolbar 'notes', html, preview_url: '/preview/notes'
    end
  end

  def test_wiki_textarea_of_the_form_builder_renders_label_textarea_and_toolbar
    with_settings text_formatting: 'common_mark' do
      builder = Redmine::Views::LabelledFormBuilder.new :issue, @issue, @redmine_view, {}
      html = builder.wiki_textarea :description, rows: 5, preview_url: '/preview/issue'

      assert_select_in html, 'label[for=issue_description]'
      assert_select_in html, 'textarea#issue_description.wiki-edit[rows="5"][name=?]', 'issue[description]'
      assert_wiki_toolbar 'issue_description', html, preview_url: '/preview/issue'
    end
  end

  def test_custom_field_tag_with_label_renders_the_toolbar_of_a_full_text_field_on_request
    field = IssueCustomField.create! name: 'Long text', field_format: 'text', text_formatting: 'full',
                                     is_for_all: true, trackers: Tracker.all
    custom_value = @issue.custom_field_values.detect { |value| value.custom_field == field }
    field_id = "issue_custom_field_values_#{field.id}"

    with_settings text_formatting: 'common_mark' do
      html = @redmine_view.custom_field_tag_with_label :issue, custom_value, wiki_toolbar: true, preview_url: '/preview/cf'

      assert_wiki_toolbar field_id, html, preview_url: '/preview/cf'
      assert_no_wiki_toolbar field_id, @redmine_view.custom_field_tag_with_label(:issue, custom_value)
    end
  end

  # A full text field in a div, as the wiki toolbar around it is a block, the others in a paragraph
  def test_custom_field_form_field_wraps_the_field_by_its_text_formatting
    full = IssueCustomField.create! name: 'Long text', field_format: 'text', text_formatting: 'full',
                                    is_for_all: true, trackers: Tracker.all
    plain = IssueCustomField.create! name: 'Plain text', field_format: 'text', text_formatting: '',
                                     is_for_all: true, trackers: Tracker.all
    values = @issue.custom_field_values.index_by(&:custom_field)

    with_settings text_formatting: 'common_mark' do
      html = @redmine_view.custom_field_form_field :issue, values[full], wiki_toolbar: true, preview_url: '/preview/cf'

      assert_select_in html, 'div.form-field > label[for=?]', "issue_custom_field_values_#{full.id}"
      assert_wiki_toolbar "issue_custom_field_values_#{full.id}", html, preview_url: '/preview/cf'
      assert_select_in @redmine_view.custom_field_form_field(:issue, values[plain]),
                       "p > textarea#issue_custom_field_values_#{plain.id}"
    end
  end

  def test_wiki_toolbar_without_toolbar_renders_no_buttons
    with_settings text_formatting: 'common_mark' do
      html = @redmine_view.wiki_toolbar 'notes', toolbar: false do
        @redmine_view.text_area_tag 'notes', 'Some text'
      end

      assert_no_wiki_toolbar 'notes', html
    end
  end

  # Only a field with full text formatting gets the toolbar, even on request
  def test_custom_field_tag_with_label_renders_no_toolbar_for_a_field_without_formatting
    field = IssueCustomField.create! name: 'Plain text', field_format: 'text', text_formatting: '',
                                     is_for_all: true, trackers: Tracker.all
    custom_value = @issue.custom_field_values.detect { |value| value.custom_field == field }

    with_settings text_formatting: 'common_mark' do
      html = @redmine_view.custom_field_tag_with_label :issue, custom_value, wiki_toolbar: true

      assert_select_in html, "textarea#issue_custom_field_values_#{field.id}"
      assert_not_includes html, 'jstBlock'
      assert_not_includes html, 'jsToolBar'
    end
  end
end

# Core calls the helpers of the text formatter on its test classes, which have
# ApplicationHelper but not the global helpers every view has
class AdditionalsWikiToolbarWithoutGlobalHelpersTest < Redmine::HelperTest
  include ApplicationHelper

  def test_heads_for_wiki_formatter_loads_the_macro_button
    with_settings text_formatting: 'common_mark' do
      heads_for_wiki_formatter
    end

    assert_select_in content_for(:header_tags), 'script[src*=?]', 'additionals_macro_button'
  end
end
