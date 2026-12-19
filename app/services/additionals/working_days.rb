# frozen_string_literal: true

module Additionals
  # The calendar of the company, the one answer for all plugins to "is this a
  # working day": the week days Redmine does not set off, less the holidays for
  # everybody (Additionals::Holidays). With all seven week days set off none is,
  # as Redmine reads the setting. Personal working calendars never count here,
  # a plugin that shows the days of a person reads them itself.
  class WorkingDays
    class << self
      # ISO numbers (1 = Monday) of the non-working week days, read as Redmine
      # reads them: all seven set off means none
      def non_working_week_days
        days = Setting.non_working_week_days
        days.is_a?(Array) && days.size < 7 ? days.map(&:to_i) : []
      end

      # True if the date falls on a non-working week day, holidays aside
      def non_working_week_day?(date)
        non_working_week_days.include? date.cwday
      end
    end

    # Sorted holidays on working week days
    attr_reader :holidays

    # @param range [Range<Date>, nil] the holidays for everybody are read for it, all of them without one
    # @param holidays [Array<Date>, nil] other holidays to use instead, e.g. those of a
    #   user (Additionals::Holidays.dates_for)
    def initialize(range = nil, holidays: nil)
      @week_days = self.class.non_working_week_days
      @holidays = (holidays || Holidays.dates(range)).to_a.reject { |date| @week_days.include? date.cwday }
      @holidays.sort!
      @holiday_set = @holidays.to_set
    end

    # True if the date is neither a non-working week day nor a holiday
    def working_day?(date)
      @week_days.exclude?(date.cwday) && @holiday_set.exclude?(date)
    end

    # True if the date is a non-working week day or a holiday
    def non_working_day?(date)
      !working_day? date
    end

    # The working days from one date to another, both included
    def dates(from, to)
      (from..to).select { |date| working_day? date }
    end

    # The number of working days from one date to another, both included. Whole
    # weeks hold the same number of working week days wherever they start, the
    # days left are counted one by one, then the holidays in between come off.
    def count(from, to)
      days = (to - from).to_i + 1
      return 0 unless days.positive?

      result = (days / 7) * (7 - @week_days.size)
      (days % 7).times do |i|
        cwday = ((from.cwday + i - 1) % 7) + 1
        result += 1 if @week_days.exclude? cwday
      end
      result - holidays_between(from, to + 1)
    end

    private

    # Holidays on or after from and before to
    def holidays_between(from, to)
      first = @holidays.bsearch_index { |date| date >= from } || @holidays.size
      last = @holidays.bsearch_index { |date| date >= to } || @holidays.size
      last - first
    end
  end
end
