# frozen_string_literal: true

if ENV['COVERAGE']
  require 'simplecov'
  SimpleCov.start :rails do
    add_filter 'init.rb'
    root File.expand_path "#{File.dirname __FILE__}/.."
  end
end

$VERBOSE = nil if ENV['SUPPRESS_WARNINGS']

require 'minitest/reporters'
Minitest::Reporters.use! [Minitest::Reporters::DefaultReporter.new, Minitest::Reporters::JUnitReporter.new]

# External requests are stubbed, the browser tests talk to their local server
require 'webmock/minitest'
WebMock.disable_net_connect! allow_localhost: true

require File.expand_path "#{File.dirname __FILE__}/../../../test/test_helper"
require File.expand_path "#{File.dirname __FILE__}/global_fixtures_helper"
require File.expand_path "#{File.dirname __FILE__}/global_test_helper"
require File.expand_path "#{File.dirname __FILE__}/crud_controller_base"
require File.expand_path "#{File.dirname __FILE__}/back_references_test_helper"

module Additionals
  module TestHelper
    include Additionals::GlobalTestHelper

    def prepare_tests
      Role.where(id: [1, 2]).find_each do |r|
        r.permissions << :save_dashboards
        r.save
      end

      Role.where(id: [1]).find_each do |r|
        r.permissions << :share_dashboards
        r.permissions << :set_system_dashboards
        r.permissions << :show_hidden_roles_in_memberbox
        r.save
      end

      Project.where(id: [1, 2]).find_each do |project|
        EnabledModule.create project:, name: 'issue_tracking'
      end
    end

    # The test environment uses a null store, cached dashboard blocks need a real one.
    def with_fragment_cache
      store = ActiveSupport::Cache::MemoryStore.new
      previous = [Rails.cache, ActionController::Base.cache_store, ActionController::Base.perform_caching]
      Rails.cache = store
      ActionController::Base.cache_store = store
      ActionController::Base.perform_caching = true
      yield
    ensure
      Rails.cache, ActionController::Base.cache_store, ActionController::Base.perform_caching = previous
    end

    def emoji_heart_tag
      '<additionals-emoji title="red heart" data-name="heart" data-unicode-version="6.0">❤️</additionals-emoji>'
    end
  end

  module PluginFixturesLoader
    include Additionals::GlobalFixturesHelper

    def plugin_fixtures_list
      custom = %i[dashboards dashboard_roles]
      custom += %i[hrm_user_types hrm_working_calendars] if AdditionalsPlugin.active_hrm?
      custom += %i[contacts contacts_projects] if AdditionalsPlugin.active_servicedesk?
      custom
    end
  end

  # Chart over core issues, as the chart blocks of the plugins define one
  class TestIssueQueryChart < AdditionalsQueryChart
    def query_class
      IssueQuery
    end

    private

    def entity_plural_label
      :label_issue_plural
    end

    def custom_field_project_key
      "#{Issue.table_name}.project_id"
    end

    def list_path(params)
      url_helpers = Rails.application.routes.url_helpers
      project ? url_helpers.project_issues_path(project, params) : url_helpers.issues_path(params)
    end
  end

  # Chart with an evaluation of its own, as plugins define one besides the
  # query charts
  class TestPayloadChart < AdditionalsChart
    def initialize(type: 'area', data: [1, 2])
      super()
      @type = type
      @data = data
    end

    def payload
      { type: @type, labels: %w[A B], datasets: [{ label: 'Pages', data: @data }],
        totalLabel: 'Quantity', colorSchema: color_schema }
    end

    def valid?
      @data.any?(&:positive?)
    end
  end

  # Chart over core issues that counts in a period of their creation
  class TestPeriodIssueQueryChart < TestIssueQueryChart
    def period_field
      'created_on'
    end
  end

  # Chart over core projects, whose default filter "active" can be applied
  class TestProjectQueryChart < AdditionalsQueryChart
    def query_class
      ProjectQuery
    end

    def open_only_label
      :label_project_plural
    end

    private

    def entity_plural_label
      :label_project_plural
    end

    def custom_field_project_key
      "#{Project.table_name}.id"
    end

    def list_path(params)
      Rails.application.routes.url_helpers.projects_path params
    end
  end

  class HelperTest < Redmine::HelperTest
    include Additionals::TestHelper
    extend PluginFixturesLoader

    fixtures(*fixtures_list)
  end

  class ControllerTest < Redmine::ControllerTest
    include Additionals::TestHelper
    extend PluginFixturesLoader

    fixtures(*fixtures_list)
  end

  class TestCase < ActiveSupport::TestCase
    include Additionals::TestHelper
    extend PluginFixturesLoader

    fixtures(*fixtures_list)
  end

  class IntegrationTest < Redmine::IntegrationTest
    include Additionals::TestHelper
    extend PluginFixturesLoader

    fixtures(*fixtures_list)
  end

  class ApiTest < Redmine::ApiTest::Base
    include Additionals::TestHelper
    extend PluginFixturesLoader

    fixtures(*fixtures_list)
  end
end
