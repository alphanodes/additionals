# frozen_string_literal: true

module SettingsTiles
  class IssueRulesTile < AdditionalsTile
    key :issues
    label :label_settings_tile_issue_rules
    topic :issues
    redmine_settings :issues
    search_terms :label_workflow

    setting :new_ticket_message, type: :text, default: "Don't forget to define acceptance criteria!"
    setting :issue_hide_max_attachments, type: :integer, min: 0, max: 1000
    setting :new_issue_on_profile, type: :boolean
    setting :issue_assign_to_me, type: :boolean
    setting :issue_note_with_author, type: :boolean
    setting :issue_link_category, type: :boolean
    setting :issue_fast_description_edit, type: :boolean
    setting :issue_change_status_in_sidebar, type: :boolean
    setting :issue_freezed_with_close, type: :boolean
    setting :issue_status_change, type: :boolean
    setting :issue_status_x, type: :list, label: :label_issue_status_change
    setting :issue_status_y, type: :string, label: :label_issue_status_change
    setting :issue_current_user_status, type: :boolean
    setting :issue_assign_to_x, type: :list, label: :label_issue_current_user_status
    setting :issue_auto_assign, type: :boolean
    setting :issue_auto_assign_status, type: :list, label: :label_issue_auto_assign
    setting :issue_auto_assign_role, type: :string, label: :label_issue_auto_assign
    setting :issue_timelog_required, type: :boolean
    setting :issue_timelog_required_tracker, type: :list, label: :label_issue_timelog_required
    setting :issue_timelog_required_status, type: :list, label: :label_issue_timelog_required
  end
end
