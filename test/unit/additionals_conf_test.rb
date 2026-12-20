# frozen_string_literal: true

require File.expand_path '../../test_helper', __FILE__

class AdditionalsConfTest < Additionals::TestCase
  # A limit asked for by a request is kept between 1 and the API limit
  def test_autocomplete_limit
    { nil => 50, '' => 50, '20' => 20, '0' => 1, '-3' => 1, '100000' => AdditionalsConf.api_limit }.each do |value, expected|
      assert_equal expected, AdditionalsConf.autocomplete_limit(value), value.inspect
    end
    assert_equal 10, AdditionalsConf.autocomplete_limit(nil, default: 10)
  end

  def test_blank_configuration_falls_back_to_default
    Redmine::Configuration.with 'additionals_test_flag' => '' do
      assert AdditionalsConf.with_system_default('ADDITIONALS_TEST_FLAG', type: 'bool', default: true)
    end
  end

  # An empty list in configuration.yml, e.g. from a template with an empty
  # variable, would switch off what the default turns on
  def test_empty_list_in_configuration_falls_back_to_default
    Redmine::Configuration.with 'additionals_test_list' => [] do
      assert_equal %w[database], AdditionalsConf.with_system_default('ADDITIONALS_TEST_LIST', type: 'array', default: %w[database])
    end
  end

  def test_missing_configuration_falls_back_to_default
    assert_equal 7, AdditionalsConf.with_system_default('ADDITIONALS_TEST_MISSING', default: 7)
  end

  # configuration.yml returns what YAML makes of a value, the environment a
  # string: 0 or "false" switches off in both, against a default of true
  def test_switch_is_on_only_for_true_or_one_in_both_sources
    { true => true, 'true' => true, 1 => true, '1' => true,
      false => false, 'false' => false, 0 => false, '0' => false, 'no' => false }.each do |value, expected|
      Redmine::Configuration.with 'additionals_test_flag' => value do
        assert_equal expected, AdditionalsConf.with_system_default('ADDITIONALS_TEST_FLAG', type: 'bool', default: !expected),
                     "configuration.yml #{value.inspect}"
      end
      next if value == false

      with_env 'ADDITIONALS_TEST_FLAG', value.to_s do
        assert_equal expected, AdditionalsConf.with_system_default('ADDITIONALS_TEST_FLAG', type: 'bool', default: !expected),
                     "environment #{value.inspect}"
      end
    end
  end

  # Empty entries are left out of both, as an empty pattern would match everything
  def test_list_is_separated_by_spaces_in_a_string_of_both_sources
    with_env 'ADDITIONALS_TEST_LIST', 'a b' do
      assert_equal %w[a b], AdditionalsConf.with_system_default('ADDITIONALS_TEST_LIST', type: 'array')
    end
    ['a b', ['a', '', nil, 'b']].each do |value|
      Redmine::Configuration.with 'additionals_test_list' => value do
        assert_equal %w[a b], AdditionalsConf.with_system_default('ADDITIONALS_TEST_LIST', type: 'array'), value.inspect
      end
    end
  end

  def test_numbers_get_their_type_from_both_sources
    { 'integer' => ['200', 200], 'float' => ['0.5', 0.5] }.each do |type, (text, number)|
      with_env 'ADDITIONALS_TEST_NUMBER', text do
        assert_equal number, AdditionalsConf.with_system_default('ADDITIONALS_TEST_NUMBER', type:), "environment #{type}"
      end
      [text, number].each do |value|
        Redmine::Configuration.with 'additionals_test_number' => value do
          assert_equal number, AdditionalsConf.with_system_default('ADDITIONALS_TEST_NUMBER', type:), "configuration.yml #{value.inspect}"
        end
      end
    end
  end

  private

  def with_env(name, value)
    ENV[name] = value
    yield
  ensure
    ENV.delete name
  end
end
