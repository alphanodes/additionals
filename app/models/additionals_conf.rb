# frozen_string_literal: true

class AdditionalsConf
  AUTOCOMPLETE_ENTRIES = 50
  API_LIMIT = 100

  class << self
    def api_limit
      @api_limit ||= with_system_default 'API_LIMIT', type: 'integer'
    end

    def autocomplete_entries
      @autocomplete_entries ||= with_system_default 'AUTOCOMPLETE_ENTRIES', type: 'integer'
    end

    # Number of entries an autocomplete returns: the limit a request asks for,
    # kept between 1 and the API limit, or +default+
    def autocomplete_limit(value, default: autocomplete_entries)
      return default if value.blank?

      value.to_i.clamp 1, api_limit
    end

    # Retrieves configuration values with flexible override mechanism
    #
    # Priority order (highest to lowest):
    # 1. ENV variable (e.g., export REPORTING_DISABLE_RAILS_LOGGER_DB=1)
    # 2. configuration.yml (e.g., reporting_disable_rails_logger_db: true)
    # 3. default parameter (can be dynamic, e.g., Rails.env.test?)
    # 4. Constant from this class
    #
    # @param const_var [String] Variable name in UPPERCASE (e.g., 'API_LIMIT')
    # @param type [String] 'string', 'bool' (via RedminePluginKit.true?), 'array' (space-separated
    #   in a string), 'integer' or 'float', for the value of ENV and of configuration.yml alike
    # @param default [Object] Default value if not found in ENV or configuration.yml
    #
    # @example Boolean with environment-aware default
    #   AdditionalsConf.with_system_default 'REPORTING_DISABLE_RAILS_LOGGER_DB',
    #                                        type: 'bool',
    #                                        default: Rails.env.test?
    #   # → Test: true (disabled), Production: false (enabled), ENV/config.yml overrides
    #
    # NOTE: ENV uses UPPERCASE, configuration.yml uses lowercase (e.g., reporting_disable_rails_logger_db)
    #
    def with_system_default(const_var, type: 'string', default: nil)
      if ENV[const_var].present?
        cast ENV.fetch(const_var), type
      elsif configured? const_var
        cast Redmine::Configuration[const_var.downcase], type
      elsif !default.nil?
        default
      else
        const_get const_var
      end
    end

    private

    # ENV holds strings, configuration.yml what YAML makes of a value: both
    # get the type asked for, so 0 or "false" is no switch turned on
    def cast(value, type)
      case type
      when 'bool' then RedminePluginKit.true? value
      when 'array' then value.is_a?(String) ? value.strip_split(' ') : Array(value).compact_blank
      when 'integer' then value.to_i
      when 'float' then value.to_f
      else value
      end
    end

    # false is a value too, e.g. to switch off what is on by default; an
    # empty list or string is none
    def configured?(const_var)
      value = Redmine::Configuration[const_var.downcase]
      value == false || value.present?
    end
  end
end
