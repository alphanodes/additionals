# frozen_string_literal: true

module Additionals
  module Patches
    # TODO(Redmine 7.0 EOL): remove, Redmine 7.1 skips its non-working dates
    # itself (https://www.redmine.org/issues/1459).
    # Redmine 7.0 schedules issues (followers, the soonest start and its check)
    # around the non-working week days only. This skips the holidays for
    # everybody of Additionals::Holidays as well, as 7.1 does: those of a plugin
    # managing holidays, without one there are none and nothing changes.
    # Otherwise the counting of 7.0 stays as it is.
    module DateCalculationPatch
      extend ActiveSupport::Concern

      included do
        prepend InstanceOverwriteMethods
      end

      module InstanceOverwriteMethods
        # Working days from from up to before to, less the holidays in between
        def working_days(from, to)
          result = super
          result.positive? ? result - additionals_holidays_count(from, to) : result
        end

        # The date after the given working days, holidays passed over push it
        # back by one more working day each, as in Redmine 7.1
        def add_working_days(date, working_days)
          return super unless working_days.positive?

          result = additionals_add_working_week_days date, working_days
          # From a non-working week day by whole weeks, 7.0 lands on that day and
          # moves on afterwards: move on first, so a holiday passed over counts
          result += 1 while non_working_week_days.include? result.cwday
          from = date
          while (skipped = additionals_holidays_count from + 1, result + 1).positive?
            from = result
            result = additionals_add_working_week_days result, skipped
          end
          next_working_date result
        end

        # The first day on or after the date that is neither a non-working week day nor a holiday
        def next_working_date(date)
          result = super
          result = super(result + 1) while additionals_holiday? result
          result
        end

        private

        # Adds working days as Redmine 7.0 does, by the non-working week days only
        def additionals_add_working_week_days(date, working_days)
          per_week = 7 - non_working_week_days.size
          weeks = working_days / per_week
          result = weeks * 7
          days_left = working_days - (weeks * per_week)
          cwday = date.cwday
          while days_left.positive?
            cwday += 1
            days_left -= 1 unless non_working_week_days.include? ((cwday - 1) % 7) + 1
            result += 1
          end
          date + result
        end

        def additionals_holiday?(date)
          Additionals::Holidays.sorted_dates.bsearch { |day| day >= date } == date
        end

        # Holidays on or after from and before to, those on a non-working week day aside
        def additionals_holidays_count(from, to)
          dates = Additionals::Holidays.sorted_dates
          first = dates.bsearch_index { |date| date >= from } || dates.size
          last = dates.bsearch_index { |date| date >= to } || dates.size
          dates[first...last].count { |date| non_working_week_days.exclude? date.cwday }
        end
      end
    end
  end
end
