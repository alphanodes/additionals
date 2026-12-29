# frozen_string_literal: true

require 'redmine_plugin_kit'

module Additionals
  VERSION = '4.8.0-main'

  MAX_CUSTOM_MENU_ITEMS = 5
  DEFAULT_MODAL_WIDTH = '350px'
  GOTO_LIST = " \xc2\xbb"
  LIST_SEPARATOR = "#{GOTO_LIST} ".freeze

  SQL_NO_RESULT_CONDITION = '1=0'
  SQL_WITH_TRUE_CONDITION = '1=1'

  include RedminePluginKit::PluginBase
  extend ExtendedSettings

  class << self
    def class_prefix(klass)
      klass_name = klass.is_a?(String) ? klass : klass.name
      klass_name.underscore.tr '/', '_'
    end

    def uri_parser
      defined?(::URI::RFC2396_PARSER) ? ::URI::RFC2396_PARSER : ::URI::DEFAULT_PARSER
    end

    # Whether an address entered by a user may become a link, the rule Redmine applies
    # to links in formatted text
    def safe_link_url?(url)
      ApplicationController.helpers.uri_with_link_safe_scheme? url.to_s
    end

    # Absolute URL of this Redmine including a sub-URI path, from the host and
    # protocol settings (parsed by core's Mailer), never from a request.
    # chomp: core's parser keeps a lone trailing slash of the setting in the host
    def redmine_url
      ActionDispatch::Http::URL.full_url_for(::Mailer.default_url_options).chomp '/'
    end

    # Scheme, host and port only, e.g. for WebAuthn origins
    def redmine_origin
      ActionDispatch::Http::URL.full_url_for(::Mailer.default_url_options.except(:script_name)).chomp '/'
    end

    # Scheme, host and port of an external URL for logs and exports. Webhook
    # URLs often carry their secret in the path (e.g. Slack), the credentials,
    # the query or the fragment, so whatever follows the origin becomes /***
    def url_origin(url)
      uri = URI.parse url.to_s
      return '***' if uri.host.blank? || uri.scheme.blank?

      origin = "#{uri.scheme}://#{uri.host}#{":#{uri.port}" unless uri.port == uri.default_port}"
      cut = !uri.path.to_s.delete('/').empty? || [uri.query, uri.userinfo, uri.fragment].any?
      cut ? "#{origin}/***" : origin
    rescue URI::InvalidURIError
      '***'
    end

    # Whether a project module is enabled in any project the user can see, for
    # the condition of a global menu entry. One query per user and request for
    # all modules, see VisibleModules.
    def visible_module?(name, user: User.current)
      VisibleModules.enabled? name, user:
    end

    def now_with_user_time_zone(user = User.current)
      if user.time_zone.nil?
        Time.current
      else
        user.time_zone.now
      end
    end

    def single_page_limit
      Setting.per_page_options_array.second || Setting.per_page_options_array.first || 25
    end

    def split_ids(phrase, limit: nil)
      limit ||= single_page_limit
      raw_ids = phrase.strip_split
      ids = []
      raw_ids.each do |id|
        if id.include? '-'
          range = id.split('-').map(&:strip)
          if range.size == 2
            left_id = range.first.to_i
            right_id = range.last.to_i
            min = [left_id, right_id].min
            max = [left_id, right_id].max
            # if range to large, take lowest numbers + last possible number
            ids << if max - min > limit
                     old_max = max
                     max = limit + min - 2
                     ids << (min..max).to_a
                     old_max
                   else
                     (min..max).to_a
                   end
          end
        else
          ids << id.to_i
        end
      end
      ids.flatten!
      ids.uniq!
      ids.take limit
    end

    def max_live_search_results
      if setting(:max_live_search_results).present?
        setting(:max_live_search_results).to_i
      else
        50
      end
    end

    # Check if PostgreSQL with pg_trgm extension is available.
    # Safe to call on MySQL (returns false).
    def postgresql_with_pg_trgm?
      return false unless ActiveRecord::Base.connection.adapter_name == 'PostgreSQL'

      ActiveRecord::Base.connection.execute(
        "SELECT 1 FROM pg_extension WHERE extname = 'pg_trgm'"
      ).any?
    rescue StandardError
      false
    end

    # Build a WHERE condition for case/accent-insensitive LIKE search.
    # Returns [sql_string, *bind_values] suitable for ActiveRecord .where(*).
    # Avoids string interpolation in where() which triggers Brakeman warnings.
    #
    # Usage:
    #   scope.where *Additionals.like_condition(columns: %w[issues.subject issues.description], value: "%term%")
    #   scope.where *Additionals.like_condition(columns: 'contacts.email', value: "%#{email}%")
    def like_condition(columns:, value:)
      cols = Array columns
      sql = cols.map { |col| Redmine::Database.like col, '?' }.join ' OR '
      [sql, *([value] * cols.size)]
    end

    # Sort key for names in any script, independent of the database collation:
    #   names.sort_by { |name| Additionals.name_sort_key name }
    # Latin letters are compared without case and accents ("Öl" next to "ober"). Characters
    # without a latin approximation are kept as they are, because transliterate turns them
    # into "?" - Cyrillic or Japanese names would all be equal and end up in random order.
    # Names are composed first (NFC), because a decomposed accent would stay a separate
    # character without a latin approximation and "é" would sort apart from itself.
    # The name itself breaks ties, so the order never depends on the input order.
    def name_sort_key(value)
      raw = value.to_s
      name = raw.unicode_normalize :nfc
      lower = name.downcase
      latin = lower.gsub(/[^\x00-\x7F]/) do |char|
        approximation = ActiveSupport::Inflector.transliterate char
        approximation == '?' ? char : approximation
      end
      [latin, lower, name, raw]
    end

    # Create a GIN trigram expression index using f_unaccent() for fast ILIKE searches.
    # Requires f_unaccent() IMMUTABLE wrapper function.
    # No-op if f_unaccent() is not available or index already exists.
    def add_trgm_index(table, column)
      return unless postgresql_f_unaccent?

      conn = ActiveRecord::Base.connection
      name = trgm_index_name table, column
      return if trgm_index_exists? conn, name

      trgm_execute_ddl conn,
                       'CREATE INDEX %<name>s ON %<table>s USING gin (f_unaccent(%<column>s) gin_trgm_ops)',
                       table, column, name
    end

    # Remove a GIN trigram index if it exists.
    # Safe to call on MySQL (no-op).
    def remove_trgm_index(table, column)
      return unless ActiveRecord::Base.connection.adapter_name == 'PostgreSQL'

      conn = ActiveRecord::Base.connection
      name = trgm_index_name table, column
      return unless trgm_index_exists? conn, name

      trgm_execute_ddl conn, 'DROP INDEX IF EXISTS %<name>s', table, column, name
    end

    def trgm_index_name(table, column)
      "idx_#{table}_#{column}_trgm"
    end

    def trgm_execute_ddl(conn, template, table, column, name)
      conn.execute format(template,
                          name: name,
                          table: conn.quote_table_name(table),
                          column: conn.quote_column_name(column))
    end

    def trgm_index_exists?(conn, name)
      conn.select_value("SELECT 1 FROM pg_indexes WHERE indexname = '#{name}'").present?
    end

    # Check if f_unaccent() IMMUTABLE wrapper function is available
    def postgresql_f_unaccent?
      return false unless ActiveRecord::Base.connection.adapter_name == 'PostgreSQL'

      ActiveRecord::Base.connection.select_value(
        "SELECT 1 FROM pg_proc WHERE proname = 'f_unaccent'"
      ).present?
    rescue StandardError
      false
    end

    def debug(message = 'running', console: false)
      if console
        RedminePluginKit::Debug.msg message
      else
        RedminePluginKit::Debug.log message
      end
    end

    # Returns the class containing the RULES constant for Textile formatting.
    # The Filter class inherits from RedCloth3 and holds RULES.
    def textile_rules_class
      Redmine::WikiFormatting::Textile::Filter
    end

    private

    # Deface is not reloaded, so its patches are prepended once and not again on every reload
    def apply_deface_patches
      # Helpers named like a template must not break the code reload in development
      prepend_once Deface::Override, Additionals::Patches::DefaceOverridePatch
      # Overrides apply to HTML templates only, not to the PDF or JS template of the same path
      prepend_once Deface::Override.singleton_class, Additionals::Patches::DefaceSearchPatch
      # Text of a Slim partial is escaped once, not twice. The railtie of Deface loads its
      # Slim converter only if Slim is loaded, which slim-rails of additionals does.
      require 'deface/slim_converter'
      prepend_once Deface::SlimConverter, Additionals::Patches::DefaceSlimConverterPatch
    end

    # Slim is not reloaded either. Its Rails handler exists once Action View is loaded.
    def apply_slim_patch
      ActiveSupport.on_load :action_view do
        Additionals.send :prepend_once, Slim::RailsTemplate, Additionals::Patches::SlimTextTemplatePatch
      end
    end

    # A reload brings a new module of the same name, which must not join the chain again
    def prepend_once(target, patch)
      target.prepend patch unless target.ancestors.any? { |mod| mod.name == patch.name }
    end

    def setup
      require_supported_database!
      # Before anything reads a setting
      SettingsTiles.load!

      loader.add_patch %w[AdminController
                          ApplicationController
                          ApplicationHelper
                          AutoCompletesController
                          CustomField
                          CustomFieldsHelper
                          Issue
                          TimeEntry
                          Mailer
                          Project
                          ProjectQuery
                          TimeEntryQuery
                          Wiki
                          WikiPage
                          ProjectsController
                          WelcomeController
                          ReportsController
                          Setting
                          SettingsController
                          SettingsHelper
                          Principal
                          Query
                          QueryFilter
                          Role
                          User
                          UserPreference]

      JobSettingsCheck.apply!

      loader.add_helper %w[Issues Wiki CustomFields]

      loader.add_helper({ controller: 'Issues', helper: 'AdditionalsCommonJournals' })

      loader.add_patch [{ target: GravatarHelper::PublicMethods, patch: 'Gravatar' },
                        { target: Redmine::Views::LabelledFormBuilder, patch: 'LabelledFormBuilder' },
                        { target: WatchersHelper, patch: 'WatchersHelper' },
                        { target: QueriesHelper, patch: 'QueriesHelper' },
                        { target: Redmine::FieldFormat::UserFormat, patch: 'UserFormat' },
                        { target: Redmine::Views::ApiTemplateHandler, patch: 'ApiTemplateHandler' },
                        { target: Redmine::Plugin, patch: 'Plugin' }, *date_calculation_patches, *wiki_toolbar_patches]

      # Filter search types based on disabled modules
      Redmine::Search.singleton_class.prepend Additionals::Patches::SearchPatch

      apply_deface_patches
      apply_slim_patch

      loader.add_global_helper [Additionals::Helpers,
                                AdditionalsAssetLoaderHelper,
                                AdditionalsClipboardHelper,
                                AdditionalsGlobalSearchHelper,
                                AdditionalsIconsHelper,
                                AdditionalsMenuHelper,
                                AdditionalsQueryChartHelper,
                                AdditionalsSelectHelper]

      add_wiki_formatting_patches

      # Apply patches and helper
      loader.apply!

      # Dashboard blocks of all plugins
      DashboardBlocks.load!

      # Macros
      loader.load_macros!

      # Load view hooks
      loader.load_view_hooks!

      # Global search providers of all plugins
      GlobalSearch.load!

      # API extensions of all plugins
      ApiExtensions.load!

      # One query for the module conditions of the core application menu
      VisibleModules.apply_to_core_menu!
    end

    # Redmine 7.0 schedules issues around the holidays of Additionals::Holidays
    # as Redmine 7.1 does around its non-working dates
    # TODO(Redmine 7.0 EOL): remove with the patch
    def date_calculation_patches
      defined?(::NonWorkingDate) ? [] : [{ target: Redmine::Utils::DateCalculation, patch: 'DateCalculation' }]
    end

    # Redmine 7.1 brings a macro button of its own and one helper for the
    # toolbars of all text formatters, also of those from other plugins
    # TODO(Redmine 7.0 EOL): always patch
    def wiki_toolbar_patches
      return [] unless core_macro_button?

      [{ target: Redmine::WikiToolbar, patch: 'WikiToolbar' },
       { target: Redmine::WikiToolbar::Helper, patch: 'FormattingHelper' }]
    end

    # TODO(Redmine 7.0 EOL): remove, it is always there
    def core_macro_button?
      defined?(Redmine::WikiToolbar) && Redmine::WikiToolbar.respond_to?(:macros)
    end

    # The helpers of Redmine 7.0 have nothing in common to patch
    # TODO(Redmine 7.0 EOL): remove
    def formatting_helper_patch(helper)
      core_macro_button? ? [] : [{ target: helper, patch: 'FormattingHelper' }]
    end

    def add_wiki_formatting_patches
      Redmine::WikiFormatting.format_names.each do |format|
        case format
        when 'common_mark'
          loader.add_patch [{ target: Redmine::WikiFormatting::CommonMark::Formatter, patch: 'FormatterCommonMark' },
                            *formatting_helper_patch(Redmine::WikiFormatting::CommonMark::Helper)]
        when 'textile'
          loader.add_patch [{ target: textile_rules_class, patch: 'FormatterTextile' },
                            *formatting_helper_patch(Redmine::WikiFormatting::Textile::Helper)]
        end
      end

      # Load Loofah scrubbers for CommonMark formatting
      loader.require_files File.join('wiki_formatting', 'common_mark', '**/*_scrubber.rb')
    end

    # Read adapter from database.yml without opening a connection, so the check
    # also works during db:create / db:drop when no database exists yet.
    def require_supported_database!
      adapter = ActiveRecord::Base.connection_db_config.adapter.to_s.downcase
      return if %w[mysql2 trilogy postgresql].include? adapter

      raise "\n\033[31madditionals plugin requires MySQL or PostgreSQL. " \
            "Detected adapter: #{adapter}. " \
            "See https://github.com/alphanodes/additionals#requirements\033[0m"
    end
  end
end

class String # rubocop:disable Style/OneClassPerFile
  def strip_split(sep = ',')
    split(sep).map(&:strip).compact_blank
  end
end

class Array # rubocop:disable Style/OneClassPerFile
  # alias for join with ', ' as seperator
  def to_comma_list
    join ', '
  end
end
