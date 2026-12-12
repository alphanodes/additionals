# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

# The helpers are called on the view context Redmine builds for its pages, not on
# modules included here: the test then sees the helpers, patches and method
# resolution of a real view.
class GlobalHelperTest < Additionals::HelperTest
  def setup
    super
    # not @view, ActionView::TestCase keeps its own view there
    @redmine_view = build_redmine_view
  end

  def test_tooltip_html_data_keeps_escaped_text_escaped_in_the_attribute
    html = @redmine_view.safe_join ['<img src=x onerror=alert(1)>', @redmine_view.tag.br, 'Q1']
    data = @redmine_view.tooltip_html_data html, css_class: 'week', follow: true
    element = Nokogiri::HTML.fragment(@redmine_view.tag.span('8', data:)).at_css 'span'

    attributes = %w[data-tooltip-html data-tooltip-class data-tooltip-follow].map { |name| element[name] }

    assert_equal ['&lt;img src=x onerror=alert(1)&gt;<br>Q1', 'week', ''], attributes
  end

  def test_macro_not_available_with_label_symbol
    html = @redmine_view.macro_not_available :label_user

    assert_select_in html, 'span.macro-not-available', text: "(#{l :label_user}: not available)"
  end

  def test_macro_not_available_with_label_string
    html = @redmine_view.macro_not_available 'Password'

    assert_select_in html, 'span.macro-not-available', text: '(Password: not available)'
  end

  # Variable cheat-sheets of any plugin are revealed by this link
  def test_link_to_show_variables_renders_link
    html = @redmine_view.link_to_show_variables

    assert_include 'class="show-variables"', html
    assert_include 'href="#"', html
    assert_not_include 'data-show-target', html
  end

  def test_link_to_show_variables_with_target_adds_data_attribute
    html = @redmine_view.link_to_show_variables target: 'my_vars_list'

    assert_include 'class="show-variables"', html
    assert_include 'data-show-target="my_vars_list"', html
  end

  def test_link_to_show_variables_without_target_adds_no_data_attribute
    html = @redmine_view.link_to_show_variables target: nil

    assert_not_include 'data-show-target', html
  end

  def test_custom_field_value_with_single_value
    field = IssueCustomField.generate! name: 'Height'
    value = CustomFieldValue.new
    value.custom_field = field
    value.value = '20'

    assert @redmine_view.custom_field_value?(value)
  end

  def test_custom_field_value_without_value
    field = IssueCustomField.generate! name: 'Height'
    value = CustomFieldValue.new
    value.custom_field = field
    value.value = ''

    assert_not @redmine_view.custom_field_value?(value)
  end

  # A multi value field without any value arrives as [nil]. That is present?, so a
  # plain check would render a label without a value.
  def test_custom_field_value_for_multi_value_field_without_value
    field = IssueCustomField.generate! name: 'Orientation', field_format: 'list',
                                       multiple: true, possible_values: %w[North South]
    value = CustomFieldValue.new
    value.custom_field = field
    value.value = [nil]

    assert_not @redmine_view.custom_field_value?(value)
  end

  def test_custom_field_value_for_multi_value_field_with_values
    field = IssueCustomField.generate! name: 'Orientation', field_format: 'list',
                                       multiple: true, possible_values: %w[North South]
    value = CustomFieldValue.new
    value.custom_field = field
    value.value = [nil, 'North']

    assert @redmine_view.custom_field_value?(value)
  end

  def test_attribute_label_with_text
    assert_equal '<span class="label">Height:</span>', @redmine_view.attribute_label('Height')
  end

  def test_attribute_label_with_locale_key
    assert_equal "<span class=\"label\">#{l :field_subject}:</span>", @redmine_view.attribute_label(:field_subject)
  end

  # A custom field brings its description along, shown as tooltip the way Redmine
  # does it for issue attributes.
  def test_attribute_label_with_custom_field_description
    field = IssueCustomField.generate! name: 'Height', description: 'In meters'
    # Only the name carries the tooltip, as in Redmine: .label has a fixed
    # width in issue details, which the dotted underline would span
    assert_equal '<span class="label"><span class="field-description" title="In meters">Height</span>:</span>',
                 @redmine_view.attribute_label(field)
  end

  def test_attribute_label_with_custom_field_without_description
    field = IssueCustomField.generate! name: 'Height'

    assert_equal '<span class="label">Height:</span>', @redmine_view.attribute_label(field)
  end

  def test_attribute_label_with_explicit_title
    assert_include 'title="own hint"', @redmine_view.attribute_label('Height', title: 'own hint')
  end

  def test_user_with_avatar
    html = @redmine_view.user_with_avatar users(:users_001)

    assert_include 'Redmine Admin', html
  end

  # The result is used as html, also as name_with_icon of the select field json
  def test_user_with_avatar_escapes_group_name
    group = Group.find 10
    group.update_column :lastname, '<img src=x onerror="alert(1)">'

    assert_equal '&lt;img src=x onerror=&quot;alert(1)&quot;&gt;', @redmine_view.user_with_avatar(group, no_link: true).to_s
  end

  # A gravatar carries no width or height, so without the size class it collapses
  # whenever the image does not arrive
  def test_avatar_gravatar_carries_size_class
    with_settings gravatar_enabled: '1' do
      assert_select_in @redmine_view.avatar(users(:users_002), size: 32), 'img.s32.gravatar.avatar'
    end
  end

  def test_avatar_gravatar_keeps_the_size_class_once_when_it_is_already_set
    with_settings gravatar_enabled: '1' do
      html = @redmine_view.avatar users(:users_002), size: 32, class: 's32'
      # Only the image itself: core may repeat the classes in data attributes,
      # e.g. for the initials that replace a missing gravatar
      classes = Nokogiri::HTML.fragment(html).at('img')['class'].split

      assert_equal 1, classes.count('s32')
    end
  end

  def test_avatar_gravatar_falls_back_to_the_default_size_class
    with_settings gravatar_enabled: '1' do
      assert_include "s#{GravatarHelper::DEFAULT_OPTIONS[:size]} ", @redmine_view.avatar(users(:users_002))
    end
  end

  def test_avatar_initials_carries_the_size_class_only_once
    with_settings gravatar_enabled: '0' do
      html = @redmine_view.avatar users(:users_002), size: 32

      assert_include 'role="img"', html
      assert_equal 1, html.scan(/\bs32\b/).size
    end
  end

  def test_link_to_url
    assert_equal 'redmine.org/test', Nokogiri::HTML.parse(@redmine_view.link_to_url('http://redmine.org/test')).xpath('//a').first.text
    assert_equal 'redmine.org/test', Nokogiri::HTML.parse(@redmine_view.link_to_url('https://redmine.org/test')).xpath('//a').first.text
  end

  def test_autocomplete_select_entries_searches_the_endpoint_with_its_parameters
    html = @redmine_view.autocomplete_select_entries 'foo', 'assignee_auto_completes', nil,
                                                     project: 'ecookbook', ajax_params: { with_me: true }
    select = Nokogiri::HTML.fragment(html).at 'select'

    assert_equal 'additionals-select', select['data-controller']
    assert_equal '/auto_completes/assignee?project_id=ecookbook&with_me=true', select['data-additionals-select-url-value']
  end

  def test_autocomplete_select_entries_takes_records_as_chosen_entries
    html = @redmine_view.autocomplete_select_entries 'foo', 'assignee_auto_completes', User.where(id: 2), multiple: true
    option = Nokogiri::HTML.fragment(html).at('select option')

    assert_equal ['2', 'selected', 'John Smith'], [option['value'], option['selected'], option.text]
  end

  def test_render_label_sum_keeps_html_safe_label_intact
    result = @redmine_view.render_label_sum '<a href="/x">file</a>'.html_safe, '1 KB'

    assert_predicate result, :html_safe?
    assert_includes result, '<a href="/x">file</a>'
  end

  def test_entity_mail_attachments_returns_all_without_journal
    issue = issues :issues_001
    attachment = Attachment.create! container: issue,
                                    file: uploaded_test_file('testfile.txt', 'text/plain'),
                                    author: users(:users_001)

    assert_includes @redmine_view.entity_mail_attachments(issue.reload, nil), attachment
  end

  # An entity that keeps its avatar as an attachment tells so by avatar_attachment?
  def test_entity_mail_attachments_leave_out_the_avatar
    issue = issues :issues_001
    avatar = Attachment.create! container: issue,
                                file: uploaded_test_file('testfile.txt', 'text/plain'),
                                author: users(:users_001)
    issue.reload.define_singleton_method(:avatar_attachment?) { |attachment| attachment == avatar }

    assert_not_includes @redmine_view.entity_mail_attachments(issue, nil), avatar
  end

  def test_entity_mail_attachments_returns_only_journal_added
    issue = issues :issues_001
    added = Attachment.create! container: issue,
                               file: uploaded_test_file('testfile.txt', 'text/plain'),
                               author: users(:users_001)
    other = Attachment.create! container: issue,
                               file: uploaded_test_file('testfile.txt', 'text/plain'),
                               author: users(:users_001)
    journal = Journal.create! journalized: issue, user: users(:users_001)
    journal.details.create! property: 'attachment', prop_key: added.id.to_s, value: added.filename

    result = @redmine_view.entity_mail_attachments issue.reload, journal

    assert_includes result, added
    assert_not_includes result, other
  end

  def test_entity_mail_attachments_empty_when_journal_has_no_attachment_detail
    issue = issues :issues_001
    Attachment.create! container: issue,
                       file: uploaded_test_file('testfile.txt', 'text/plain'),
                       author: users(:users_001)
    journal = Journal.create! journalized: issue, user: users(:users_001), notes: 'note only'

    assert_empty @redmine_view.entity_mail_attachments(issue.reload, journal)
  end
  # link_to_issue_with_subject

  def test_link_to_issue_with_subject_puts_the_subject_inside_the_link
    issue = issues :issues_001

    html = @redmine_view.link_to_issue_with_subject issue

    assert_include ">##{issue.id}: #{issue.subject}</a>", html
    assert_include "/issues/#{issue.id}", html
  end

  # The whole entry carries the issue's state, so core's a.issue.closed strikes
  # the line through instead of the number alone.
  def test_link_to_issue_with_subject_carries_the_state_classes
    issue = issues :issues_008

    assert_predicate issue, :closed?
    assert_include 'closed', @redmine_view.link_to_issue_with_subject(issue)
    assert_not_include 'closed', @redmine_view.link_to_issue_with_subject(issues(:issues_001))
  end

  def test_link_to_issue_with_subject_can_name_the_tracker
    issue = issues :issues_001

    assert_include ">#{issue.tracker} ##{issue.id}: ", @redmine_view.link_to_issue_with_subject(issue, tracker: true)
  end

  def test_link_to_issue_with_subject_shortens_on_request_and_keeps_the_full_text_as_title
    issue = issues :issues_001
    issue.update_columns subject: 'a' * 80

    html = @redmine_view.link_to_issue_with_subject issue.reload, truncate: 20

    assert_include '...', html
    assert_include %(title="#{'a' * 80}"), html
  end

  def test_link_to_issue_with_subject_escapes_the_subject
    issue = issues :issues_001
    issue.update_columns subject: '<script>alert(1)</script>'

    html = @redmine_view.link_to_issue_with_subject issue.reload

    assert_not_include '<script>', html
    assert_include '&lt;script&gt;', html
  end

  # Each saved query once, linked as the block tells, with its description if
  # it has one; an unsaved query is left out
  def test_render_query_sources_name_the_saved_queries
    query = IssueQuery.create! name: 'Bugs', description: 'Bugs of the team', user: users(:users_001),
                               visibility: Query::VISIBILITY_PUBLIC
    plain = IssueQuery.create! name: 'Plain', user: users(:users_001), visibility: Query::VISIBILITY_PUBLIC
    queries = [query, plain, IssueQuery.new(name: '_', description: 'unsaved'), nil, IssueQuery.find(query.id)]
    html = Nokogiri::HTML.fragment(@redmine_view.render_query_sources(queries) { |entry| "/issues?query_id=#{entry.id}" })

    assert_equal([["/issues?query_id=#{query.id}", 'Bugs', 'Bugs of the team'], ["/issues?query_id=#{plain.id}", 'Plain', nil]],
                 html.css('.query-source').map { |row| [row.at_css('a')['href'], row.at_css('a').text, row.at_css('.wiki')&.text&.strip] })
    assert html.at_css('.query-source svg use[href*="icon--filter"]')
  end
end
