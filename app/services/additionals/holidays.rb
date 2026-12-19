# frozen_string_literal: true

module Additionals
  # Days off on top of the non-working week days, the one answer for all
  # plugins. Redmine 7.1 registers them as non-working dates
  # (https://www.redmine.org/issues/1459). A plugin that manages holidays
  # itself prepends its own answer, which then applies everywhere.
  class Holidays
    # The sorted holidays for everybody, read once per request or job, see
    # sorted_dates
    class Current < ActiveSupport::CurrentAttributes
      attribute :sorted_dates
    end

    class << self
      # Sorted dates off for everybody, within range or all without one
      def dates(range = nil)
        non_working_dates range
      end

      # Sorted dates off for user, a plugin may add regional ones
      def dates_for(_user, range = nil)
        dates range
      end

      # { user id => sorted dates off } for a list of users, as dates_for for each
      # of them; a plugin with regional holidays loads them at once
      def dates_by_user(users, range = nil)
        users.to_h { |user| [user.id, dates_for(user, range)] }
      end

      def holiday?(date)
        dates(date..date).any?
      end

      # Sorted dates off for everybody, cached for the request or job: for
      # scheduling, which asks for every relation and issue
      def sorted_dates
        Current.sorted_dates ||= dates
      end

      # A plugin managing holidays clears it when one is saved or deleted
      def clear_cache
        Current.reset
      end

      # TODO(Redmine 7.0 EOL): drop the check
      def non_working_dates(range = nil)
        return [] unless defined?(::NonWorkingDate)

        dates = NonWorkingDate.sorted_dates
        range ? dates.select { |date| range.cover? date } : dates.dup
      end
    end
  end
end
