# frozen_string_literal: true

module Additionals
  # Whether a project module is enabled in any project the user can see, the
  # question of every global menu entry. All module names are read with one
  # query per user and request or job instead of one query per menu entry.
  class VisibleModules
    # { user id => names } of the request or job. Keyed by user, because
    # User.current changes within a request, e.g. for mails to other users.
    class Current < ActiveSupport::CurrentAttributes
      attribute :names_by_user
    end

    # Core application menu entries with the permission and module of their
    # condition
    CORE_APPLICATION_MENU = { issues: %i[view_issues issue_tracking],
                              time_entries: %i[view_time_entries time_tracking],
                              gantt: %i[view_gantt gantt],
                              calendar: %i[view_calendar calendar],
                              news: %i[view_news news] }.freeze

    # Where core registers these entries
    CORE_MENU_SOURCE = 'lib/redmine/preparation.rb'

    class << self
      # Not include?, which a class has already (Module#include?)
      def enabled?(name, user: User.current)
        names(user || User.current).include? name.to_s
      end

      # Conditions of the core entries replaced by apply_to_core_menu!, for the
      # test that compares them with the replacement
      def core_conditions
        @core_conditions ||= {}
      end

      # Same answer as the core conditions with one query for all entries. The
      # entries keep url, caption and position; only the condition changes.
      # Runs on every code reload, after core registered its entries again.
      # A condition that is not the one of core (a plugin replaced it, or it
      # was replaced here before) stays as it is.
      def apply_to_core_menu!
        menu = Redmine::MenuManager.items :application_menu
        CORE_APPLICATION_MENU.each do |name, (permission, module_name)|
          item = menu.children.detect { |node| node.name == name }
          next unless core_condition? item&.condition

          core_conditions[name] = item.condition
          item.instance_variable_set :@condition, condition_for(permission, module_name)
        end
      end

      # Within a request or job the answer is kept. Functional tests run their
      # requests without the executor of Rails and clear it after changing
      # modules or memberships between two requests.
      def clear_cache
        Current.reset
      end

      private

      def names(user)
        by_user = Current.names_by_user ||= {}
        by_user[user.id] ||= EnabledModule.where(project: Project.visible(user)).distinct.pluck(:name).to_set
      end

      def condition_for(permission, module_name)
        proc { User.current.allowed_to?(permission, nil, global: true) && enabled?(module_name) }
      end

      def core_condition?(condition)
        condition.respond_to?(:source_location) &&
          condition.source_location&.first.to_s.end_with?(CORE_MENU_SOURCE)
      end
    end
  end
end
