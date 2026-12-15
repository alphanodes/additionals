# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

# Redmine 7.0 schedules issues around the holidays for everybody of
# Additionals::Holidays as Redmine 7.1 does around its non-working dates.
# Wednesday 2030-03-13 and Sunday 2030-03-17 are holidays, weekends are off.
# TODO(Redmine 7.0 EOL): remove
class DateCalculationTest < Additionals::TestCase
  def setup
    skip 'Redmine 7.1 skips its non-working dates itself' if defined?(::NonWorkingDate)

    Additionals::Holidays::Current.sorted_dates = [Date.new(2030, 3, 13), Date.new(2030, 3, 17)]
    @issue = Issue.new
  end

  def test_skips_holidays_like_non_working_week_days
    with_settings non_working_week_days: %w[6 7] do
      assert_equal Date.new(2030, 3, 14), @issue.next_working_date(Date.new(2030, 3, 13))
      # Tuesday, Thursday, Friday, Monday, Tuesday: a holiday on a Sunday takes no further day
      assert_equal [Date.new(2030, 3, 14), Date.new(2030, 3, 19)],
                   [@issue.add_working_days(Date.new(2030, 3, 12), 1), @issue.add_working_days(Date.new(2030, 3, 11), 5)]
      # counted as Redmine 7.0 counts, from Monday up to before the next Monday
      assert_equal 4, @issue.working_days(Date.new(2030, 3, 11), Date.new(2030, 3, 18))
    end
  end

  # A follower starts after the holiday, and Redmine checks its start against that day
  def test_schedules_a_follower_after_a_holiday
    with_settings non_working_week_days: %w[6 7] do
      first = Issue.generate! start_date: Date.new(2030, 3, 11), due_date: Date.new(2030, 3, 12)
      second = Issue.generate! start_date: Date.new(2030, 3, 12), due_date: Date.new(2030, 3, 12)
      IssueRelation.create! issue_from: first, issue_to: second, relation_type: IssueRelation::TYPE_PRECEDES

      assert_equal [Date.new(2030, 3, 14), Date.new(2030, 3, 14)], second.reload.values_at(:start_date, :due_date)
      second.start_date = Date.new 2030, 3, 13

      assert_not second.valid?
    end
  end

  # Holidays Wednesday to Friday 2030-03-20 to 22 in a row: a count passing
  # them, landing on one or starting on one goes on to Monday
  def test_skips_holidays_in_a_row
    Additionals::Holidays::Current.sorted_dates = (Date.new(2030, 3, 20)..Date.new(2030, 3, 22)).to_a

    with_settings non_working_week_days: %w[6 7] do
      assert_equal [Date.new(2030, 3, 25), Date.new(2030, 3, 25), Date.new(2030, 3, 26)],
                   [@issue.add_working_days(Date.new(2030, 3, 19), 1), @issue.add_working_days(Date.new(2030, 3, 21), 1),
                    @issue.add_working_days(Date.new(2030, 3, 19), 2)]
      assert_equal Date.new(2030, 3, 25), @issue.next_working_date(Date.new(2030, 3, 20))
      assert_equal 2, @issue.working_days(Date.new(2030, 3, 18), Date.new(2030, 3, 25))
    end
  end

  # From Saturday 2030-03-09 by a whole week of working days Redmine 7.0 lands
  # on Monday 2030-03-18; the holiday on Wednesday 2030-03-13 takes one more day
  def test_counts_a_holiday_from_a_non_working_day_by_whole_weeks
    with_settings non_working_week_days: %w[6 7] do
      assert_equal Date.new(2030, 3, 19), @issue.add_working_days(Date.new(2030, 3, 9), 5)
    end
  end

  # A follower keeps its working days when Redmine moves it: Monday to Thursday
  # around the holiday on Wednesday are three, Monday to Wednesday a week later too
  def test_reschedules_a_follower_with_its_working_days
    with_settings non_working_week_days: %w[6 7] do
      first = Issue.generate! start_date: Date.new(2030, 3, 11), due_date: Date.new(2030, 3, 15)
      second = Issue.generate! start_date: Date.new(2030, 3, 11), due_date: Date.new(2030, 3, 14)
      IssueRelation.create! issue_from: first, issue_to: second, relation_type: IssueRelation::TYPE_PRECEDES

      assert_equal [Date.new(2030, 3, 18), Date.new(2030, 3, 20)], second.reload.values_at(:start_date, :due_date)
    end
  end

  # Without holidays every answer is that of Redmine 7.0, also from a non-working
  # day, for whole weeks of working days and with other non-working week days
  def test_answers_as_redmine_without_holidays
    Additionals::Holidays::Current.sorted_dates = []
    # the method of Redmine itself, behind the patch prepended to its module
    core = ->(name, *args) { Issue.new.method(name).super_method.call(*args) }

    assert_equal Additionals::Patches::DateCalculationPatch::InstanceOverwriteMethods,
                 Issue.new.method(:add_working_days).owner

    [%w[6 7], %w[7], %w[5 6 7], []].each do |days_off|
      with_settings non_working_week_days: days_off do
        (Date.new(2030, 3, 4)..Date.new(2030, 3, 17)).each do |date|
          assert_equal core.call(:next_working_date, date), Issue.new.next_working_date(date), "#{days_off} #{date}"
          (0..12).each do |count|
            assert_equal core.call(:add_working_days, date, count), Issue.new.add_working_days(date, count),
                         "#{days_off} #{date} + #{count}"
            assert_equal core.call(:working_days, date, date + count), Issue.new.working_days(date, date + count),
                         "#{days_off} #{date} to + #{count}"
          end
        end
      end
    end
  end

  # A holiday saved or deleted counts from then on, also within the same request:
  # the dates read before are gone, the next call reads them again
  def test_clearing_the_cache_reads_the_holidays_again
    Additionals::Holidays::Current.sorted_dates = [Date.new(2099, 1, 1)]
    Additionals::Holidays.clear_cache

    assert_not_includes Additionals::Holidays.sorted_dates, Date.new(2099, 1, 1)
    assert_equal Additionals::Holidays.dates, Additionals::Holidays::Current.sorted_dates
  end
end
