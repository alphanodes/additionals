# frozen_string_literal: true

module Additionals
  module Patches
    module AutoCompletesControllerPatch
      extend ActiveSupport::Concern

      included do
        include AdditionalsQueriesHelper
        include AdditionalsIconsHelper
        include InstanceMethods

        before_action :find_search_term
        # Core finds the project without asking whether the user may see it;
        # the lists of users and groups would show the members of a private
        # project to anybody
        before_action :require_visible_project
      end

      module InstanceMethods
        def issue_assignee
          scope = issue_assignee_scope

          render_params = { search_term: @search_term }
          render_params[:with_me] = RedminePluginKit.true? params[:with_me] if params.key? :with_me
          render_params[:me_value] = params[:me_value] if params.key? :me_value

          if params[:issue_id].present?
            issue = Issue.visible.find_by id: params[:issue_id]
            render_params[:involved_principals] = issue_involved_principals(issue) if issue
          end

          render_grouped_users_for_select_field(scope, use_assignment_frequency: true, apply_assignee_format: true, **render_params)
        end

        def assignee
          scope = @project ? @project.assignable_principals.visible : Principal.assignable

          render_grouped_users_for_select_field scope, search_term: @search_term, use_assignment_frequency: true,
                                                       apply_assignee_format: true
        end

        def authors
          scope = @project ? @project.users.visible : User.active.visible

          render_grouped_users_for_select_field scope, search_term: @search_term
        end

        def custom_field_users
          cf = CustomField.find_by id: params[:custom_field_id], field_format: 'user'
          return render json: [] unless cf

          scope = custom_field_users_scope cf
          return render json: [] if scope.nil?

          # As core (https://www.redmine.org/issues/44376): "<< me >>" only for single value fields that offer users
          render_params = { search_term: @search_term,
                            with_me: !cf.multiple? && cf.format.additionals_principal_types(cf).include?('User') }
          render_params[:me_value] = params[:me_value] if params.key? :me_value

          render_grouped_users_for_select_field(scope, **render_params)
        end

        def grouped_users
          scope = @project ? @project.users.visible : User.visible
          scope = scope.where.not id: params[:user_id] if params[:user_id].present?
          scope = scope.active if RedminePluginKit.true? params[:active_only]

          render_params = { search_term: @search_term,
                            with_ano: RedminePluginKit.true?(params[:with_ano]),
                            with_me: RedminePluginKit.true?(params[:with_me]) }
          render_params[:me_value] = params[:me_value] if params.key? :me_value

          render_grouped_users_for_select_field(scope, **render_params)
        end

        # user and groups
        def grouped_principals
          scope = @project ? @project.assignable_principals.visible : Principal.assignable

          render_params = { search_term: @search_term,
                            with_me: RedminePluginKit.true?(params[:with_me]),
                            # Assignee ordering only when the caller flags an assignee context
                            # (e.g. entity assigned_to selects); watcher/plain principal picks omit it.
                            apply_assignee_format: RedminePluginKit.true?(params[:assignee_format]) }
          render_params[:me_value] = params[:me_value] if params.key? :me_value

          render_grouped_users_for_select_field(scope, **render_params)
        end

        private

        # Assignable principals of the project; with the tracker of an issue form
        # only those who may see its issues, as in the assignee select of Redmine
        def issue_assignee_scope
          tracker = @project && params[:tracker_id].present? && @project.trackers.find_by(id: params[:tracker_id])
          return Principal.assignable_for_issues @project unless tracker

          ::Additionals::AssignableUsersOptimizer.issue_assignable_users_relation @project, tracker:
        end

        # Mirrors the user scope of Additionals::Patches::UserFormatPatch#possible_values_records
        # so the suggestions of select fields match the plain <select> options:
        #   '1' => all visible principals (incl. locked), '4' => all active visible principals,
        #   else => project members (optionally narrowed by the configured roles).
        # Principals are users, groups or both, depending on the custom field (https://www.redmine.org/issues/21026).
        # Returns nil when the project-based scopes are requested without a project.
        def custom_field_users_scope(custom_field)
          principals = custom_field.format.additionals_scope_principals custom_field
          return principals if principals
          return unless @project

          scope = @project.principals.visible.where type: custom_field.format.additionals_principal_types(custom_field)
          role_ids = custom_field.user_role.is_a?(Array) ? custom_field.user_role.map(&:to_s).compact_blank.map(&:to_i) : []
          return scope if role_ids.empty?

          scope.where "#{Member.table_name}.id IN (SELECT DISTINCT member_id" \
                      " FROM #{MemberRole.table_name} WHERE role_id IN (?))", role_ids
        end

        def require_visible_project
          render_404 if @project && !@project.visible?
        end

        def find_search_term
          @search_term = build_search_query_term params
        end

        def issue_involved_principals(issue)
          issue.involved_principals.select { |p| @search_term.blank? || p.name.downcase.include?(@search_term.downcase) }
        end
      end
    end
  end
end
