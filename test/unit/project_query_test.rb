# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class ProjectQueryTest < Additionals::TestCase
  def setup
    super
    User.current = users :users_001
  end

  # Core loads the dates into the records of its relation: a further scope on it would load
  # the projects again without them, and each project would ask for its date
  def test_results_scope_keeps_the_preloaded_last_activity_dates
    query = ProjectQuery.new name: '_', column_names: %w[name last_activity_date]

    assert_predicate query.results_scope, :loaded?
  end
end
