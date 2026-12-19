# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

class WorkingDaysTest < Additionals::TestCase
  # Monday, 2030-03-04
  MONDAY = Date.new 2030, 3, 4
  # Days from start to end: before it, the same day, a week and more
  LENGTHS = [-1, 0, 1, 6, 7, 13, 40].freeze

  def test_non_working_week_days_are_read_as_redmine_reads_them
    with_settings non_working_week_days: %w[5 6] do
      assert_equal [5, 6], Additionals::WorkingDays.non_working_week_days
      assert Additionals::WorkingDays.non_working_week_day?(MONDAY + 4)
      assert_not Additionals::WorkingDays.non_working_week_day?(MONDAY + 6)
    end

    with_settings non_working_week_days: %w[1 2 3 4 5 6 7] do
      assert_empty Additionals::WorkingDays.non_working_week_days
    end
  end

  def test_working_days_skip_non_working_week_days_and_holidays
    with_settings non_working_week_days: %w[6 7] do
      # The holiday on a Saturday counts once only
      days = Additionals::WorkingDays.new holidays: [MONDAY + 2, MONDAY + 5]

      assert_equal [MONDAY + 2], days.holidays
      assert days.working_day?(MONDAY)
      assert days.non_working_day?(MONDAY + 2)
      assert days.non_working_day?(MONDAY + 6)
      assert_equal [MONDAY, MONDAY + 1, MONDAY + 3, MONDAY + 4, MONDAY + 7], days.dates(MONDAY, MONDAY + 7)
    end
  end

  def test_count_matches_the_working_days_for_any_start_and_length
    with_settings non_working_week_days: %w[5 6] do
      days = Additionals::WorkingDays.new holidays: [MONDAY + 3, MONDAY + 10, MONDAY + 30]

      (0..6).each do |offset|
        from = MONDAY + offset
        LENGTHS.each do |length|
          to = from + length

          assert_equal days.dates(from, to).size, days.count(from, to), "#{from} to #{to}"
        end
      end
    end
  end

  def test_all_seven_week_days_set_off_leave_every_day_a_working_day
    with_settings non_working_week_days: %w[1 2 3 4 5 6 7] do
      days = Additionals::WorkingDays.new holidays: []

      assert_equal 7, days.count(MONDAY, MONDAY + 6)
    end
  end

  # The non-working dates of Redmine 7.1 within the range, those on a non-working
  # week day aside
  def test_holidays_for_everybody_are_read_for_the_range
    skip 'Redmine 7.1 only' unless defined?(::NonWorkingDate)
    skip 'holidays are managed by a plugin' if Additionals::Holidays.method(:dates).owner != Additionals::Holidays.singleton_class

    [MONDAY + 2, MONDAY + 5, MONDAY + 40].each { |date| NonWorkingDate.create! date:, name: 'Holiday' }

    with_settings non_working_week_days: %w[6 7] do
      assert_equal [MONDAY + 2], Additionals::WorkingDays.new(MONDAY..(MONDAY + 30)).holidays
    end
  end
end
