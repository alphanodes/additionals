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

    # The tabs of the plugin settings as tiles of the extended settings
    def register_settings_tiles
      tiles = Additionals::SettingsTiles
      tiles.register plugin_id, :general,
                     label: :label_settings_tile_contents_display, topic: :general, icon: 'additionals', icon_plugin: 'additionals',
                     partial: 'additionals/settings/general',
                     settings: { account_login_bottom: { type: :text },
                                 global_sidebar: { type: :text },
                                 global_footer: { type: :text },
                                 open_external_urls: { type: :boolean, default: true },
                                 add_go_to_top: { type: :boolean },
                                 emoji_support: { type: :boolean },
                                 legacy_smiley_support: { type: :boolean },
                                 remove_help: { type: :boolean, if: ->(_schema) { !AdditionalsPlugin.active_hrm? } },
                                 global_search: { type: :boolean },
                                 max_live_search_results: { type: :integer, min: 1, max: 2000, default: 50 },
                                 disabled_modules: { type: :list } }
      tiles.register plugin_id, :issues,
                     label: :label_settings_tile_issue_rules, topic: :issues, icon: 'additionals', icon_plugin: 'additionals',
                     partial: 'additionals/settings/issues',
                     settings: { new_ticket_message: { type: :text, default: "Don't forget to define acceptance criteria!" },
                                 issue_hide_max_attachments: { type: :integer, min: 0, max: 1000 },
                                 new_issue_on_profile: { type: :boolean },
                                 issue_assign_to_me: { type: :boolean },
                                 issue_note_with_author: { type: :boolean },
                                 issue_link_category: { type: :boolean },
                                 issue_fast_description_edit: { type: :boolean },
                                 issue_change_status_in_sidebar: { type: :boolean },
                                 issue_freezed_with_close: { type: :boolean },
                                 issue_status_change: { type: :boolean },
                                 issue_status_x: { type: :list },
                                 issue_status_y: { type: :string },
                                 issue_current_user_status: { type: :boolean },
                                 issue_assign_to_x: { type: :list },
                                 issue_auto_assign: { type: :boolean },
                                 issue_auto_assign_status: { type: :list },
                                 issue_auto_assign_role: { type: :string },
                                 issue_timelog_required: { type: :boolean },
                                 issue_timelog_required_tracker: { type: :list },
                                 issue_timelog_required_status: { type: :list } }
      tiles.register plugin_id, :wiki,
                     label: :label_settings_tile_wiki_sidebar_pdf, topic: :wiki, icon: 'additionals', icon_plugin: 'additionals',
                     partial: 'additionals/settings/wiki',
                     settings: { global_wiki_sidebar: { type: :text },
                                 wiki_pdf_remove_title: { type: :boolean },
                                 wiki_pdf_remove_attachments: { type: :boolean } }
      tiles.register plugin_id, :macros,
                     label: :label_macro_plural, topic: :texts_editor, icon: 'additionals', icon_plugin: 'additionals',
                     partial: 'additionals/settings/macros',
                     settings: { hidden_macros_in_toolbar: { type: :list } }
      tiles.register plugin_id, :web_apis,
                     label: 'Google Maps', topic: :integrations, icon: 'additionals', icon_plugin: 'additionals',
                     partial: 'additionals/settings/web_apis',
                     settings: { google_maps_api_key: { type: :string } }
    end

    def setup
      require_supported_database!

      loader.add_patch %w[AdminController
                          ApplicationController
                          ApplicationHelper
                          AutoCompletesController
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
                          Principal
                          Query
                          QueryFilter
                          Role
                          User
                          UserPreference]

      JobSettingsCheck.apply!
      register_settings_tiles

      loader.add_helper %w[Issues
                           Wiki
                           CustomFields]

      loader.add_helper({ controller: 'Issues', helper: 'AdditionalsCommonJournals' })

      loader.add_patch [{ target: GravatarHelper::PublicMethods, patch: 'Gravatar' },
                        { target: Redmine::Views::LabelledFormBuilder, patch: 'LabelledFormBuilder' },
                        { target: WatchersHelper, patch: 'WatchersHelper' },
                        { target: QueriesHelper, patch: 'QueriesHelper' },
                        { target: Redmine::FieldFormat::UserFormat, patch: 'UserFormat' },
                        { target: Redmine::Views::ApiTemplateHandler, patch: 'ApiTemplateHandler' }]

      # Filter search types based on disabled modules
      Redmine::Search.singleton_class.prepend Additionals::Patches::SearchPatch

      # Helpers named like a template must not break the code reload in development.
      # Deface is not reloaded, so the patch is prepended once and not again on every reload.
      unless Deface::Override.ancestors.any? { |mod| mod.name == 'Additionals::Patches::DefaceOverridePatch' }
        Deface::Override.prepend Additionals::Patches::DefaceOverridePatch
      end

      # Text of a Slim partial is escaped once, not twice. The railtie of Deface loads its
      # Slim converter only if Slim is loaded, which slim-rails of additionals does.
      require 'deface/slim_converter'
      unless Deface::SlimConverter.ancestors.any? { |mod| mod.name == 'Additionals::Patches::DefaceSlimConverterPatch' }
        Deface::SlimConverter.prepend Additionals::Patches::DefaceSlimConverterPatch
      end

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
    end

    def add_wiki_formatting_patches
      Redmine::WikiFormatting.format_names.each do |format|
        case format
        when 'common_mark'
          loader.add_patch [{ target: Redmine::WikiFormatting::CommonMark::Formatter, patch: 'FormatterCommonMark' }]
          loader.add_patch [{ target: Redmine::WikiFormatting::CommonMark::Helper, patch: 'FormattingHelper' }]
        when 'textile'
          loader.add_patch [{ target: textile_rules_class, patch: 'FormatterTextile' },
                            { target: Redmine::WikiFormatting::Textile::Helper, patch: 'FormattingHelper' }]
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
