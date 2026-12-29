# frozen_string_literal: true

require 'zip'
require File.expand_path "#{File.dirname __FILE__}/locale_key_usage"
require File.expand_path "#{File.dirname __FILE__}/plugin_check_usage"
require File.expand_path "#{File.dirname __FILE__}/select_library_usage"

# Reset process-global state before every test so test order does not affect
# outcomes when tests run in the same parallel worker. I18n part mirrors
# Redmine core's own fix in commit a01ff5a5a (https://www.redmine.org/issues/44116). User.current is an
# established plugin-test convention (hundreds of explicit per-test resets in
# our plugin family) that we centralize here.
#
# Implemented as a setup block on ActiveSupport::TestCase (not as an instance
# method on the GlobalTestHelper mixin) so the reset fires via Rails callbacks
# regardless of whether subclasses define their own `def setup` without
# calling super - which is common across our plugin tests.
ActiveSupport::TestCase.setup do
  I18n.locale = I18n.default_locale # rubocop:disable Rails/I18nLocaleAssignment
  User.current = nil
end

# webmock/minitest resets its stubs and the history of requests in the teardown
# method of Minitest::Test, which a `def teardown` without super skips: stubs and
# requests of one test then leak into the next one (assert_requested counts them).
# The callback runs whatever a subclass does.
ActiveSupport::TestCase.teardown do
  WebMock.reset! if defined? WebMock
end

# travel_to of Rails replaces Time.new and returns a plain Time for subclasses too.
# Zip::DOSTime then lacks its own methods, and writing a ZIP or XLSX file fails with
# "undefined method 'to_binary_dos_time'" (rubyzip 3.10.0 and later).
# Remove this once travel_to respects subclasses of Time.
module DosTimeUnderTravelTo
  def new(*args, **)
    return super if args.empty?

    Class.instance_method(:new).bind_call(self, *args, **)
  end
end
Zip::DOSTime.singleton_class.prepend DosTimeUnderTravelTo

module Additionals
  # Defines the standard I18n tests on the given test class. Plugins use this in their
  # i18n_test.rb to avoid duplicating identical boilerplate; only the
  # plugin-specific metadata stays in the plugin's test file.
  def self.define_i18n_tests(test_class, plugin:, control_string:, control_english:, allowed_missing: [],
                             missing_locales: [], extra_locales: [])
    test_class.class_eval do
      include Redmine::I18n unless include? Redmine::I18n

      define_method :test_valid_languages do
        assert_kind_of Array, valid_languages
        assert_kind_of Symbol, valid_languages.first
      end

      define_method :test_locales_validness do
        assert_locales_validness plugin:, control_string:, control_english:
      end

      define_method :test_required_locales do
        assert_required_locales plugin:, missing_locales:, extra_locales:
      end

      define_method :test_used_locale_keys_are_resolvable do
        assert_used_locale_keys_resolvable plugin:, allowed_missing:
      end
    end
  end

  module GlobalTestHelper
    def after_setup
      return super unless defined?(Bullet) && Bullet.enable?

      Bullet.unused_eager_loading_enable = false
      Bullet.raise = true
      # @see https://github.com/flyerhzm/bullet#safe-list
      # ignore missing n+1 problems in redmine core
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Attachment', association: :author
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Attachment', association: :container
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Board', association: :messages
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Dashboard', association: :author
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Dashboard', association: :dashboard_roles
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Dashboard', association: :project
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Issue', association: :assigned_to
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Issue', association: :category
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Issue', association: :custom_values
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Issue', association: :fixed_version
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Issue', association: :parent
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Issue', association: :tracker
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Journal', association: :details
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Journal', association: :journal_message
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Journal', association: :journalized
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Member', association: :member_roles
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Member', association: :project
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Message', association: :attachments
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Message', association: :children
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Message', association: :parent
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'News', association: :attachments
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :attachments
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :boards
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :contacts
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :dashboards
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :db_entries
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :documents
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :helpdesk_setting
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :invoice_setting
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :invoices
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :issues
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :messenger_setting
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :news
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :parent
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :passwords
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :repositories
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :tag_taggings
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :taggings
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :time_entries
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :versions
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Project', association: :wiki
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'TimeEntry', association: :automation_schedule
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'TimeEntry', association: :reporting_cost
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Tracker', association: :default_status
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'User', association: :preference
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'Version', association: :attachments
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiContent', association: :page
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiPage', association: :attachments
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiPage', association: :content
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiPage', association: :links_from
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiPage', association: :tag_taggings
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiPage', association: :taggings
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiPage', association: :wiki
      Bullet.add_safelist type: :n_plus_one_query, class_name: 'WikiPage', association: :wiki_page_votes
      Bullet.start_request
      super
    end

    def before_teardown
      super
      return unless defined?(Bullet) && Bullet.enable?

      Bullet.perform_out_of_channel_notifications if Bullet.notification?
      Bullet.end_request
      Bullet.raise = false
    end

    def assert_select_td_column(column_name, colspan: nil)
      c = column_name.to_s
                     .gsub('issue.cf', 'issue_cf')
                     .gsub('project.cf', 'project_cf')
                     .gsub('user.cf', 'user_cf')
                     .tr('.', '-')

      spec = "td.#{c}"
      spec << "[colspan='#{colspan}']" if colspan

      assert_select spec
    end

    # The textarea with the wiki toolbar, in the response or in the given html:
    # inside the server rendered toolbar of Redmine 7.1 with its buttons, behind it
    # the script of the jsToolBar of Redmine 7.0 (https://www.redmine.org/issues/43259)
    # TODO(Redmine 7.0 EOL): keep the toolbar element only
    def assert_wiki_toolbar(field_id, html = nil, preview_url: nil)
      if defined? Redmine::WikiToolbar
        selector = +'div.jstBlock[data-controller=wiki-toolbar]'
        selector << "[data-wiki-toolbar-preview-url-value=\"#{preview_url}\"]" if preview_url

        assert_select_response_or_html html, "#{selector} textarea##{field_id}"
        assert_select_response_or_html html, "#{selector}:has(textarea##{field_id}) .jstTabs .jstElements"
      else
        body = html || response.body

        assert_select_in body, "textarea##{field_id}"
        assert_includes body, "new jsToolBar(document.getElementById('#{field_id}'))"
        assert_includes body, "setPreviewUrl('#{preview_url}')" if preview_url
      end
    end

    # The textarea without buttons and preview of the wiki toolbar. Redmine 7.1 may
    # still render the toolbar element around it, for its keyboard shortcuts.
    # TODO(Redmine 7.0 EOL): drop the jsToolBar check
    def assert_no_wiki_toolbar(field_id, html = nil)
      assert_select_response_or_html html, "textarea##{field_id}"
      assert_select_response_or_html html, '.jstTabs', count: 0
      assert_not_includes html || response.body, 'jsToolBar'
    end

    def assert_select_response_or_html(html, ...)
      html ? assert_select_in(html, ...) : assert_select(...)
    end

    # Assert against the top menu, matching both the Redmine 6.x (#top-menu) and
    # the Redmine master (nav.top-menu) layout.
    def assert_top_menu(selector, *, &)
      assert_select("#top-menu #{selector}, nav.top-menu #{selector}", *, &)
    end

    # Dasherized names (last css class) of the main top-menu items, excluding the
    # account menu, in document order. Works for both top-menu layouts.
    def top_menu_item_names
      css_select('#top-menu > ul > li > a, nav.top-menu .top-menu__links:not(#account) > ul > li > a')
        .map { |a| a['class'].to_s.split.last }
    end

    # The values of the filter +field+ in the link of the page to a filtered
    # list (link_to_query_filter), sorted; nil without such a link
    def query_filter_link_values(field)
      css_select('a.icon-list').each do |link|
        params = Rack::Utils.parse_nested_query URI(link['href']).query
        return Array(params.dig('v', field)).sort if Array(params['f']).include? field
      end
      nil
    end

    def assert_select_totalable_columns(columns)
      assert_select 'p.query-totals' do
        columns.each do |column_name|
          c = column_name.to_s
                         .tr('_', '-')

          assert_select ".total-for-#{c} span.value"
        end
      end
    end

    def assert_select_grouped_column(column_name)
      assert_select 'tr.group.open', {}, "grouped_by with #{column_name} is missing tr.group.open"
    end

    def assert_select_query_tr(inline_columns:, block_columns:, inline_tr_select:, block_tr_select:, with_checkbox: true)
      assert_select inline_tr_select do
        inline_columns.each do |column_name|
          assert_select_td_column column_name
        end
      end

      colspan = inline_columns.count
      colspan += 1 if with_checkbox
      assert_select block_tr_select do
        block_columns.each do |column_name|
          assert_select_td_column column_name, colspan:
        end
      end
    end

    def with_plugin_settings(plugin, settings, &)
      change_plugin_settings plugin, settings
      yield
    ensure
      restore_plugin_settings plugin
    end

    # A plugin with extended settings reads its settings from AdditionalsSetting,
    # they are changed there (declared ones typed); any other in its plugin
    # settings of Redmine
    def change_plugin_settings(plugin, settings)
      return if change_extended_settings plugin, settings

      instance_variable_set :"@saved_#{plugin}_settings", Setting.send(:"plugin_#{plugin}").dup
      new_settings = Setting.send(:"plugin_#{plugin}").dup
      settings.each do |key, value|
        new_settings[key] = value
      end

      Setting.send :"plugin_#{plugin}=", new_settings
    end

    def restore_plugin_settings(plugin)
      extended = instance_variable_get :"@saved_extended_#{plugin}_settings"
      return AdditionalsSetting.write plugin, extended if extended

      settings = instance_variable_get :"@saved_#{plugin}_settings"
      if settings
        Setting.send :"plugin_#{plugin}=", settings
      else
        Rails.logger.warn "warning: restore_plugin_settings could not restore settings for #{plugin}"
      end
    end

    # Writes the settings of a plugin with extended settings, true if it has them
    def change_extended_settings(plugin, settings)
      return false unless Additionals::ExtendedSettings.used_by? plugin

      changes = settings.to_h.symbolize_keys
      stored = AdditionalsSetting.values plugin
      instance_variable_set(:"@saved_extended_#{plugin}_settings", changes.keys.index_with { |key| stored[key] })
      AdditionalsSetting.write plugin, AdditionalsSetting.typed_changes(plugin, changes)
      true
    end

    # Offers the user scope on user fields of the given customized classes for
    # the block, as a plugin does for its own entities (e.g. 'Issue', where no
    # plugin registers it)
    def with_user_scope_for(*class_names)
      format = Redmine::FieldFormat::UserFormat
      saved = format.user_scope_class_names
      format.user_scope_class_names = saved | class_names
      yield
    ensure
      format.user_scope_class_names = saved
    end

    def assert_sorted_equal(list1, list2, comment = nil)
      assert_equal list1.sort, list2.sort, comment
    end

    def assert_query_sort_order(table_css, column, action: nil, list_columns: [], params: {})
      action = :index if action.blank?
      column = column.to_s
      column_css = column.tr('_', '-').gsub('.', '\.')
      columns = (list_columns << column).uniq

      params[:sort] = "#{column}:asc"
      params[:c] = columns

      get(action, params:)

      assert_response :success
      assert_select "table.list.#{table_css}.sort-by-#{column_css}.sort-asc"

      params[:sort] = "#{column}:desc"

      get(action, params:)

      assert_response :success
      assert_select "table.list.#{table_css}.sort-by-#{column_css}.sort-desc"
    end

    # Verify locale files of a plugin are complete, consistent and actually
    # translated. Powered by i18n-tasks: detects missing keys, inconsistent
    # interpolation variables and locales that fall back to English. The
    # locale list is auto-detected from config/locales/*.yml in the plugin.
    def assert_locales_validness(plugin:, control_string:, control_english:)
      require 'i18n/tasks'

      locales = assert_plugin_locale_files plugin

      task = I18n::Tasks::BaseTask.new(
        base_locale: 'en',
        locales:,
        # %{locale} is i18n-tasks placeholder syntax, not Ruby string formatting
        data: { read: ["plugins/#{plugin}/config/locales/%{locale}.yml"] }, # rubocop:disable Style/FormatStringToken
        search: { paths: ["plugins/#{plugin}/lib"] }
      )

      assert_includes task.locales, 'en', "Plugin #{plugin} must have config/locales/en.yml"

      task.locales.each do |lang|
        assert set_language_if_valid(lang), "Locale '#{lang}' is not in Redmine valid_languages"
        if lang == 'en'
          assert_equal control_english, l(control_string),
                       "control_string :#{control_string} in en.yml must equal #{control_english.inspect}"
        else
          assert_not_equal control_english, l(control_string),
                           "Translation for :#{control_string} in #{lang}.yml equals " \
                           "English #{control_english.inspect} - locale appears untranslated"
        end
      end

      missing = task.missing_diff_forest task.locales - [task.base_locale], task.base_locale

      assert_empty missing,
                   "Plugin #{plugin}: missing translation keys per locale:\n#{i18n_format_forest missing}"

      inconsistent = task.inconsistent_interpolations

      assert_empty inconsistent,
                   "Plugin #{plugin}: inconsistent interpolations:\n#{i18n_format_forest inconsistent}"

      without_one = locale_plurals_without_one plugin, locales

      assert_empty without_one,
                   "Plugin #{plugin}: plural forms without 'one', count 1 raises I18n::InvalidPluralizationData:\n" \
                   "#{without_one.join "\n"}"
    ensure
      set_language_if_valid 'en'
    end

    # Redmine loads every config/locales/*.yml of a plugin, so besides the locales
    # themselves a plugin may ship additions to a locale owned by someone else
    # (e.g. redmine_core_de.yml with German translations of Redmine core strings).
    # Those are named <purpose>_<language>.yml and are no locale of their own.
    def assert_plugin_locale_files(plugin)
      languages = valid_languages.map(&:to_s)
      files = Rails.root.glob("plugins/#{plugin}/config/locales/*.yml").map { |file| File.basename file, '.yml' }

      assert_not_empty files, "Plugin #{plugin} has no locale files"

      locales, additions = files.partition { |name| languages.include? name }
      unknown = additions.reject { |name| languages.include? name.split('_').last }

      assert_empty unknown,
                   "Plugin #{plugin}: config/locales/#{unknown.to_comma_list} is neither a locale nor " \
                   'an addition to one (expected <purpose>_<language>.yml)'

      locales.sort
    end

    # The keys of a pluralized translation
    PLURAL_KEYS = %w[zero one two few many other].freeze

    # Redmine loads no plural rules, so count 1 asks for 'one' in every
    # language, also in those without a singular such as ja or zh. i18n-tasks
    # follows the rules of these languages and accepts 'other' alone there.
    def locale_plurals_without_one(plugin, locales)
      locales.flat_map do |lang|
        data = YAML.safe_load_file Rails.root.join("plugins/#{plugin}/config/locales/#{lang}.yml"), aliases: true
        plural_paths_without_one(data[lang]).map { |key| "#{lang}: #{key}" }
      end
    end

    def plural_paths_without_one(node, path = [])
      return [] unless node.is_a? Hash

      keys = node.keys.map(&:to_s)
      return keys.include?('one') ? [] : [path.join('.')] if keys.include?('other') && (keys - PLURAL_KEYS).empty?

      node.flat_map { |key, value| plural_paths_without_one value, path + [key] }
    end

    # The locales every plugin of the family offers
    REQUIRED_LOCALES = %w[cs de en es fr it ja ko pl pt-BR ru uk zh zh-TW].freeze

    # Locales a plugin still lacks and locales it offers beyond REQUIRED_LOCALES
    # are declared, so neither comes or goes unnoticed. A declaration that no
    # longer holds fails as well, so the lists cannot go stale.
    def assert_required_locales(plugin:, missing_locales: [], extra_locales: [])
      problems = locale_set_problems(assert_plugin_locale_files(plugin), missing_locales:, extra_locales:)

      assert_empty problems, "Plugin #{plugin}: #{problems.join '; '}"
    end

    def i18n_format_forest(forest)
      out = []
      forest.each do |locale_node|
        keys = []
        locale_node.keys { |k, _| keys << k }
        next if keys.empty?

        out << "  #{locale_node.key}:"
        keys.each { |k| out << "    #{k}" }
      end
      out.join "\n"
    end

    def assert_dashboard_query_blocks(blocks = [])
      blocks.each do |block_def|
        block_def[:user_id]
        @request.session[:user_id] = block_def[:user_id].presence || 2
        @request.headers['Accept'] = 'text/html'
        @request.headers['X-Requested-With'] = 'XMLHttpRequest'
        get block_def[:action].presence || :show,
            params: { dashboard_id: block_def[:dashboard_id],
                      block: block_def[:block],
                      project_id: block_def[:project] }

        assert_response :success, "assert_response for #{block_def[:block]}"
        assert_select "table.list.#{block_def[:entities_class]}"
      end
    end

    # The settings forms of the blocks send declared settings only
    # (DashboardBlocks::Base.setting), so no setting is added to a form alone.
    # A form built from the declared settings sends exactly those that apply.
    # Renders a dashboard with the blocks as admin: a welcome dashboard from a
    # test of WelcomeController, a project dashboard from one of
    # ProjectsController with project, another type (e.g. of a plugin) with
    # dashboard_type from a test of its controller. Every block of blocks must show a form.
    def assert_dashboard_block_settings_declared(blocks, project: nil, layout_settings: {}, dashboard_type: nil)
      @request.session[:user_id] = 1
      User.current = User.find 1
      type = dashboard_type || (project ? DashboardContentProject::TYPE_NAME : DashboardContentWelcome::TYPE_NAME)
      dashboard = Dashboard.create! name: 'Block settings', dashboard_type: type, author: User.current,
                                    visibility: Dashboard::VISIBILITY_PUBLIC, layout: { 'left' => blocks }, layout_settings: layout_settings
      dashboard.content_project = project if project
      get project ? :show : :index, params: { id: project&.identifier, dashboard_id: dashboard.id }.compact

      form_keys = dashboard_block_form_keys

      assert_equal blocks.sort, (blocks & form_keys.keys).sort, 'blocks without a settings form'
      undeclared = form_keys.filter_map do |block, keys|
        missing = keys - dashboard.content.block_settings_definitions(block).to_h.keys
        "#{block}: #{missing.to_comma_list}" if missing.any?
      end

      assert_empty undeclared, 'settings sent but not declared'
      assert_empty dashboard_block_settings_without_field(dashboard, blocks, form_keys), 'declared settings without a field'
    end

    # Every block renders on a dashboard as admin, and a block loaded after the
    # page also with the request the browser sends: no server error and no
    # error of the block. For an integration test; blocks of project
    # dashboards with project, of another dashboard type (e.g. of a plugin)
    # with dashboard_type and the path of its page.
    def assert_dashboard_blocks_render(blocks, project: nil, layout_settings: {}, dashboard_type: nil, path: nil)
      log_user 'admin', 'admin'
      User.current = User.find 1
      dashboard_type ||= project ? DashboardContentProject::TYPE_NAME : DashboardContentWelcome::TYPE_NAME
      path ||= project ? "/projects/#{project.identifier}" : '/'
      dashboard = Dashboard.create! name: 'Blocks render', dashboard_type:, author: User.current,
                                    visibility: Dashboard::VISIBILITY_PUBLIC, layout: { 'left' => blocks }, layout_settings: layout_settings
      get path, params: { dashboard_id: dashboard.id }

      assert_response :success
      assert_empty dashboard_block_render_errors(blocks), 'blocks that do not render'
      assert_empty dashboard_block_data_check_errors, 'blocks with an invalid data_check_class'
    end

    # All loaded blocks, also those no render test shows (behind a permission,
    # a module or another plugin): an invalid data check fails at render time
    def dashboard_block_data_check_errors
      DashboardBlocks.all.filter_map do |block|
        block.data_check_chart
        nil
      rescue ArgumentError => e
        e.message
      end
    end

    # Reads the page first: each request of a block replaces the response
    def dashboard_block_render_errors(blocks)
      missing = blocks.select { |block| css_select("#block-#{block}").empty? }
      async_urls = blocks.index_with do |block|
        css_select("#block-#{block} [data-render-async-url-value]").first&.[]('data-render-async-url-value')
      end

      missing.map { |block| "#{block}: not on the page" } + async_urls.compact.filter_map do |block, url|
        get url, xhr: true, headers: { 'Accept' => 'text/html' }
        next "#{block}: #{response.status}" unless response.successful?

        "#{block}: block error" if css_select('#errorExplanation').any?
      end
    end

    # Per block the name and the description (nil without) of the saved query
    # it shows as where its values come from (render_query_sources), nil for a
    # block without it; on the dashboard assert_dashboard_blocks_render created before
    def dashboard_block_query_sources(blocks, query, project: nil)
      dashboard = Dashboard.where(name: 'Blocks render').last
      get project ? "/projects/#{project.identifier}" : '/', params: { dashboard_id: dashboard.id }
      pages = blocks.index_with do |block|
        url = css_select("#block-#{block} [data-render-async-url-value]").first&.[]('data-render-async-url-value')
        url || css_select("#block-#{block}").to_html
      end
      pages.transform_values do |page|
        if page.start_with? '/'
          get page, xhr: true, headers: { 'Accept' => 'text/html' }
          page = response.body
        end
        source = Nokogiri::HTML.fragment(page).at_css(".query-source:has(a[href*='query_id=#{query.id}'])")
        source && [source.at_css('a').text, source.at_css('.wiki')&.text&.strip]
      end
    end

    # Settings that apply but have no field in the form built from them
    def dashboard_block_settings_without_field(dashboard, blocks, form_keys)
      blocks.filter_map do |block|
        dashboard_block = dashboard.content.dashboard_block block, settings: dashboard.layout_settings(block), dashboard: dashboard
        next unless dashboard_block.generated_settings_form?

        missing = dashboard_block.settings_form_fields.pluck(:key) - form_keys[block]
        "#{block}: #{missing.to_comma_list}" if missing.any?
      end
    end

    def dashboard_block_form_keys
      css_select('[name^="settings["]').each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |field, keys|
        block, key = field['name'].match(/\Asettings\[(\w+)\]\[(\w+)\]/)&.captures
        keys[block] |= [key.to_sym] if key
      end
    end

    # Return the columns that are displayed in the list
    def columns_in_projects_list
      css_select('table.projects thead th').map(&:text)
    end

    # For a functional test of AdditionalsSettingsController (admin logged in):
    # every field a tile of the plugin renders is declared in the settings of
    # the tile. Saving a tile ignores an undeclared field, without a hint.
    # The plugin registers no settings of Redmine, they live in its tiles only.
    # Every setting has a name, the one its form shows (see
    # assert_settings_tile_labels): the search of the extended settings finds
    # it by that name. A tile complements only a tab of Redmine that exists.
    # Every text field has its width (see assert_settings_tile_text_field_widths).
    def assert_settings_tiles_declare_their_fields(plugin)
      tiles = SettingsTiles.all.select { |tile| tile.plugin == plugin.to_s && tile.form? }

      assert_predicate tiles, :any?, "#{plugin} has no tile with settings"
      assert_nil Redmine::Plugin.find(plugin).settings, "#{plugin} registers settings of Redmine"

      SettingsTiles.of_plugin(plugin).select(&:partial).each do |tile|
        assert @controller.lookup_context.exists?(tile.partial, [], true), "partial #{tile.partial} of tile #{tile.key} is missing"
      end
      unknown_terms = SettingsTiles.of_plugin(plugin).flat_map(&:search_terms).grep(Symbol).reject { |term| I18n.exists? term, :en }

      assert_empty unknown_terms, "search terms of #{plugin} without a locale key"
      tabs = SettingsController.helpers.administration_settings_tabs.map { |tab| tab[:name].to_sym }

      SettingsTiles.of_plugin(plugin).select(&:redmine_settings).each do |tile|
        assert_includes tabs, tile.redmine_settings, "tile #{tile.key} complements no tab of the settings of Redmine"
      end

      tiles.each do |tile|
        get :show, params: { plugin_id: tile.plugin, id: tile.key }

        assert_response :success
        names = css_select('#content form [name^="settings["]').map { |field| field['name'][/\Asettings\[([^\]]+)\]/, 1] }

        assert_empty names.uniq - tile.settings.keys.map(&:to_s), "undeclared fields of tile #{tile.key}"
        assert_settings_tile_labels tile
        assert_settings_tile_text_field_widths tile
      end
    end

    # Without a width of its own a text field is as narrow as the browser makes
    # it (about 20 characters), which cuts off urls, addresses and keys. The
    # page of a tile gives none: a field has a size or lies in .fixed-form.
    def assert_settings_tile_text_field_widths(tile)
      selector = %w[text url email password search].map { |type| "#content form input[type=#{type}]" }.join ', '
      narrow = css_select(selector).filter_map do |field|
        field['name'] unless field['size'].present? || field.ancestors('.fixed-form').any?
      end

      assert_empty narrow, "text fields of tile #{tile.key} without size and outside of .fixed-form"
    end

    # Each setting of a tile has a name its form shows: the label of its
    # field, or for a field without one of its own (e.g. checkboxes, the
    # columns of a list) e.g. the legend of its fieldset. A setting the form
    # does not render right now needs a name all the same.
    def assert_settings_tile_labels(tile)
      form_text = css_select('#content form').text.squish
      tile.settings.each_key do |key|
        label = tile.setting_label key

        assert label.present?, "setting #{key} of tile #{tile.key} has no name: declare label: or add label_#{key}"

        rendered = css_select("#content form [name='settings[#{key}]'], #content form [name^='settings[#{key}][']").any?

        assert_includes form_text, label, "name of setting #{key} of tile #{tile.key} is not on its form" if rendered
      end
    end

    # A global menu entry is shown with its module enabled in a visible project
    # and gone once no project has the module. The user needs the permission of
    # the entry, settings of the entry are set by the caller.
    def assert_menu_item_needs_visible_module(menu, name, module_name, user: users(:users_001))
      User.current = user
      node = Redmine::MenuManager.items(menu).root.children.detect { |item| item.name == name }

      assert node, "#{menu} #{name} is not registered"

      projects(:projects_001).enable_module! module_name
      Additionals::VisibleModules.clear_cache

      assert node.allowed?(user, nil), "#{menu} #{name} with module #{module_name}"

      EnabledModule.where(name: module_name.to_s).delete_all
      Additionals::VisibleModules.clear_cache

      assert_not node.allowed?(user, nil), "#{menu} #{name} without module #{module_name}"
    ensure
      Additionals::VisibleModules.clear_cache
      User.current = nil
    end

    # matching: counts only the queries matching this pattern, e.g. /additional_taggings/
    def count_sql_queries(matching: nil)
      queries = []
      subscriber = ActiveSupport::Notifications.subscribe 'sql.active_record' do |_name, _started, _finished, _unique_id, data|
        next if data[:name] == 'SCHEMA' || (matching && !data[:sql].match?(matching))

        queries << data[:sql]
      end

      yield
      queries.size
    ensure
      ActiveSupport::Notifications.unsubscribe subscriber if subscriber
    end

    # The answer of an API path in both formats, as parsed JSON and as XML
    # document, for API tests (they have credentials) checking an API extension:
    #
    #   json, xml = api_get_json_and_xml '/groups', headers: credentials('admin')
    def api_get_json_and_xml(path, params: {}, headers: {})
      %w[json xml].map do |format|
        get "#{path}.#{format}", params:, headers: headers

        assert_response :success

        format == 'json' ? response.parsed_body : Nokogiri::XML(response.body)
      end
    end

    # The view context Redmine builds for the pages of a controller. Helper tests
    # call the helpers on it instead of including modules, so they see the
    # helpers, patches and method resolution of a real view. Pass the controller
    # of the pages the helper is used on: the one of ApplicationController only
    # has the global helpers. Keep it in @redmine_view, ActionView::TestCase uses
    # @view itself.
    def build_redmine_view(controller_class = ApplicationController)
      controller_class.new.tap { |c| c.request = ActionDispatch::TestRequest.create }.view_context
    end

    # The text part of the last mail contains the given texts as entered, without HTML entities
    def assert_unescaped_text_mail(*texts)
      body = ActionMailer::Base.deliveries.last.text_part.decoded

      texts.each { |text| assert_includes body, text }
      assert_no_match(/&(amp|lt|gt|quot|#\d+);/, body)
    end

    # Captures everything written to Rails.logger while the block runs and returns
    # it as a string, so a test can assert that a code path stays silent.
    def capture_rails_log
      original_logger = Rails.logger
      log = StringIO.new
      Rails.logger = ActiveSupport::Logger.new log
      yield
      log.string
    ensure
      Rails.logger = original_logger
    end

    # Validates that all Deface overrides of a plugin still match their target elements.
    # This simulates Deface's runtime behavior by applying overrides in sequence order,
    # so it can detect hash conflicts caused by earlier overrides modifying the template.
    #
    # Overrides belong to a plugin by the prefix of their name, not by the path of their
    # partial: overrides built from :text have no partial and would be skipped silently.
    #
    # @param name_prefix [String] prefix every override name of the plugin starts with,
    #   e.g. 'my-plugin' for 'my-plugin-add-issue-field'
    # @param optional_templates [Boolean] pass true when the plugin overrides templates of an
    #   optional third party plugin. Such a template is absent wherever that plugin is not
    #   installed - the CI for example - and the override simply never applies there, which is
    #   not a defect. Templates that ARE present stay checked, so nothing is lost where the
    #   plugin is installed. Never pass it for core templates: a core template that cannot be
    #   found is exactly the drift this assertion exists for.
    #
    # Example usage in plugin test:
    #   def test_deface_overrides_have_valid_hashes
    #     assert_deface_overrides_valid name_prefix: 'my-plugin'
    #   end
    #
    # Asserts that every patch a plugin ships really reached a class.
    #
    # A patch only takes effect if `loader.add_patch` names it AND the module
    # lands in the target's ancestors. Both halves fail silently: a patch file
    # nobody registered, or a registration whose target class was renamed,
    # simply does nothing - and every test of that plugin still passes. The
    # loader itself is no help here, it clears its patch list after applying.
    #
    # `conditional:` names the patches that are registered behind a condition
    # (`add_patch 'WikiPage' if Redmine::Plugin.installed? 'other_plugin'`).
    # Those are inactive wherever the condition is false - the CI installs far
    # fewer plugins than a developer machine - so they are not reported. Naming
    # them is the point: it keeps the set of patches that this environment does
    # NOT cover visible and reviewable instead of silently absent.
    #
    # Example usage in plugin test:
    #   def test_patches_are_applied
    #     assert_plugin_patches_applied MyPlugin, conditional: %w[WikiPage]
    #   end
    #
    # conditional names the patches that are registered behind an optional
    # plugin - they reach nothing where that plugin is absent, which is why the
    # assertion has to be told about them. Everything else must arrive.
    # A locale key that only exists in a plugin further down the dependency
    # chain resolves on a developer machine, where everything is installed, and
    # turns into "translation missing" at a customer running without that
    # optional plugin. Nothing fails, so only this check notices.
    #
    # Deliberately reads the permitted locale files instead of asking I18n:
    # at runtime every installed plugin has contributed its keys already, so
    # I18n would resolve them all and the test would pass everywhere but the
    # isolated CI.
    #
    # allowed_missing lists keys that were checked and found unreachable
    # without their origin plugin (guarded by AdditionalsPlugin.active_*?, by
    # a view hook only that plugin fires, ...). An entry is documentation:
    # it says someone followed the call path and it holds.
    def assert_used_locale_keys_resolvable(plugin:, allowed_missing: [])
      usage = Additionals::LocaleKeyUsage
      directory = Redmine::Plugin.find(plugin).directory
      plugins_dir = File.dirname directory
      available = usage.core_locale_keys(Rails.root.to_s) | usage.locale_keys_of(File.join(directory, 'config/locales/en.yml'))
      usage.required_plugin_ids(plugins_dir, plugin.to_s).each do |dep|
        available |= usage.locale_keys_of File.join(plugins_dir, dep, 'config/locales/en.yml')
      end
      # redmine_automation loads its directories out of every plugin, code there
      # runs only with redmine_automation installed
      used = usage.used_locale_keys(directory).filter_map do |key, files|
        key if files.any? { |file| !usage.automation_owned? file }
      end.to_set

      missing = used - available - allowed_missing.map(&:to_s)
      stale = allowed_missing.map(&:to_s) - used.to_a

      assert_empty missing,
                   "Locale keys used but resolvable neither through redmine core, the plugin's own " \
                   "locales nor a required plugin: #{missing.to_a.sort.to_comma_list}"
      assert_empty stale,
                   "allowed_missing names keys the plugin no longer uses: #{stale.sort.to_comma_list}"
    end

    def assert_plugin_patches_applied(plugin, conditional: [])
      applied = applied_module_ids
      names = plugin_patch_names plugin
      unused = []

      # an exception for a patch that no longer exists silences the assertion for
      # a name nobody watches any more
      assert_empty Array(conditional) - names,
                   "conditional names without a patch file: #{(Array(conditional) - names).join ', '}"

      names.each do |name|
        next if Array(conditional).include? name

        mod = "#{plugin.plugin_id.camelize}::Patches::#{name}Patch".safe_constantize
        if mod.nil?
          unused << "#{name}: #{plugin.plugin_id.camelize}::Patches::#{name}Patch does not exist"
        elsif applied.exclude? mod.object_id
          unused << "#{name}: the module is in no class - add_patch is missing or its target is gone"
        end
      end

      assert_empty unused,
                   "Patches that reach nothing:\n#{unused.join "\n"}"
    end

    # Plugins ask AdditionalsPlugin.active_<name>? whether another plugin is
    # there. Redmine::Plugin.installed? would skip the module lock, init.rb runs
    # while later plugins are not registered yet, and a check at load time
    # (class body, setup, migration) has to pass force: true, because the
    # module lock may change while the process runs.
    def assert_plugin_checks_through_additionals(plugin_id)
      directory = Redmine::Plugin.find(plugin_id).directory
      own_implementation = plugin_id.to_s == 'additionals' ? %w[app/models/additionals_plugin.rb] : []

      assert_empty PluginCheckUsage.direct_installed_checks(directory, except: own_implementation),
                   'Redmine::Plugin.installed? instead of AdditionalsPlugin.active_<name>?'
      assert_no_match(/AdditionalsPlugin\.active_/, File.read(File.join(directory, 'init.rb')),
                      'init.rb checks for a plugin while the plugins still register')
      assert_empty PluginCheckUsage.unforced_load_time_checks(directory),
                   'AdditionalsPlugin check at load time without force: true'
    end

    # Select fields are rendered by the helpers of additionals and handled
    # through its events and AdditionalsSelect. Only additionals knows the
    # library behind them, a plugin talking to it would break with an update
    # or a switch of the library.
    def assert_select_fields_through_additionals(plugin_id)
      hits = SelectLibraryUsage.hits Redmine::Plugin.find(plugin_id).directory

      assert_empty hits, "select field library used directly:\n#{hits.join "\n"}"
    end

    # permission :name, controller: :action, read: true puts read: true into the
    # actions hash, Redmine then knows an action "read/true" and the option is
    # lost: a read permission fails in closed projects, require: :member lets
    # non-members in. No error, no warning - only this notices. The actions
    # need braces as soon as options follow.
    def assert_permission_options_applied(plugin_id)
      directory = Redmine::Plugin.find(plugin_id).directory
      names = Dir.glob('{init.rb,lib/**/*.rb}', base: directory).flat_map do |file|
        File.read(File.join(directory, file)).scan(/\bpermission\s+:(\w+)/).flatten
      end
      stray = names.uniq.filter_map do |name|
        permission = Redmine::AccessControl.permission name.to_sym
        options = permission&.actions&.grep %r{\A(?:read|require|public|project_module)/}
        "#{name}: #{options.to_comma_list}" if options.present?
      end

      assert_empty stray, "Permission options taken as actions, put the actions in braces:\n#{stray.join "\n"}"
    end

    # Charts are drawn by the additionals-chart Stimulus controller from the
    # payload of an AdditionalsChart. A chart built in a view escapes the
    # shared look, the tests of the controller and the escaping of names.
    def assert_charts_drawn_from_payload(plugin_id)
      directory = Redmine::Plugin.find(plugin_id).directory
      inline = Dir.glob('app/views/**/*.{slim,erb}', base: directory).select do |view|
        File.read(File.join(directory, view)).match?(/new\s+Chart\s*\(/)
      end

      assert_empty inline, 'Charts drawn in a view instead of from a payload (AdditionalsChart#payload)'
    end

    # A permission check of an export that compares params[:format] or
    # request.format lets the export through, when the address has no extension
    # and the Accept header names the format: Rails negotiates from it.
    # additionals_export_requested? takes both.
    def assert_export_checks_through_additionals(plugin_id)
      directory = Redmine::Plugin.find(plugin_id).directory
      hits = Dir.glob('{app,lib}/**/*.rb', base: directory).sort!.flat_map do |file|
        File.readlines(File.join(directory, file)).each_with_index.filter_map do |line, index|
          next unless line.match?(/params\[:format\]|request\.format\.\w+\?/) &&
                      line.match?(/allowed_to\?|export_allowed\?|deny_access|render_403/)

          "#{file}:#{index + 1}: #{line.strip}"
        end
      end

      assert_empty hits, "export check without additionals_export_requested?:\n#{hits.join "\n"}"
    end

    # A live search advertises its search terms with info_fields. A term without
    # a filter finds nothing, and no feature test notices that.
    def assert_live_search_fields_filterable(plugin_id)
      directory = Redmine::Plugin.find(plugin_id).directory
      missing = Dir.glob(File.join(directory, 'lib/live_search/*.rb')).flat_map do |file|
        klass = "LiveSearch::#{File.basename(file, '.rb').camelize}".constantize
        filters = klass.send(:minidusen_syntax).fields.keys
        klass.info_fields.filter_map { |field| "#{klass.name}: #{field}" unless filters.include? field.to_s }
      end

      assert_empty missing, 'advertised in info_fields without a filter'
    end

    def assert_deface_overrides_valid(name_prefix:, optional_templates: false)
      prefix = "#{name_prefix}-"
      invalid_overrides = []
      checked_overrides = 0

      # rubocop:disable-next Rails/FindEach -- Deface::Override.all returns a Hash, not ActiveRecord::Relation
      Deface::Override.all.each do |virtual_path, overrides_hash|
        # Collect overrides we care about for this template
        relevant_overrides = overrides_hash.select do |_name, override|
          override.respond_to?(:args) && override.name.to_s.start_with?(prefix)
        end

        next if relevant_overrides.empty?

        template_path = deface_resolve_template_path virtual_path
        if template_path.nil?
          invalid_overrides << "#{virtual_path}: template not found" unless optional_templates
          next
        end

        # Get ALL overrides for this template, sorted by sequence (like Deface does at runtime)
        all_overrides_sorted = overrides_hash.values.sort_by(&:sequence)

        # Parse template once and reuse the doc object to avoid re-parsing artifacts
        source = File.read template_path
        doc = Deface::Parser.convert source

        # Apply overrides in sequence order, validating our overrides as we go
        all_overrides_sorted.each do |override|
          elements = doc.css override.selector

          # If this is one of our overrides, validate it
          if relevant_overrides.value? override
            checked_overrides += 1

            if override.args[:original].blank?
              invalid_overrides << "#{override.name}: no :original defined, so a changed anchor stays unnoticed"
            elsif elements.empty?
              invalid_overrides << "#{override.name}: selector '#{override.selector}' finds no elements"
            else
              actual_hash = if override.args[:closing_selector].present?
                              # Range-based hash: Deface joins all nodes in the range before hashing
                              # (see Deface::OriginalValidator#validate_original line 11)
                              range = deface_find_range doc, override
                              # map(&:to_s) is required: range is a Nokogiri NodeSet, not a plain Array
                              Digest::SHA1.hexdigest(range.map(&:to_s).join.gsub(/\s/, '')) if range # rubocop:disable Style/MapJoin
                            else
                              Digest::SHA1.hexdigest(elements.first.to_s.gsub(/\s/, ''))
                            end
              expected_hash = override.args[:original]

              if actual_hash && actual_hash != expected_hash
                invalid_overrides << "#{override.name}: expected hash '#{expected_hash}', got '#{actual_hash}'"
              end
            end
          end

          # Simulate applying this override by modifying the doc in place
          deface_simulate_override_in_place doc, override if elements.any?
        end
      end

      assert_empty invalid_overrides,
                   "Deface overrides with invalid hashes:\n#{invalid_overrides.join "\n"}"
      assert_predicate checked_overrides, :positive?,
                       "No deface override starts with '#{prefix}' - the plugin prefix is probably wrong"
    end

    def WikiPage.generate(**options)
      content = options.delete(:content) || 'Example text'

      WikiPage.new(**options).tap do |page|
        page.title ||= 'Wiki test page'
        page.wiki ||= Project.find(1).wiki
        page.author ||= User.find 2 if defined?(page.author)
        page.content = WikiContent.new text: content
      end
    end

    def WikiPage.generate!(**options)
      WikiPage.find_by(title: options[:title])&.delete if options[:title]
      WikiPage.generate(**options).tap(&:save!)
    end

    private

    def locale_set_problems(locales, missing_locales: [], extra_locales: [])
      missing = REQUIRED_LOCALES - locales
      extra = locales - REQUIRED_LOCALES

      { 'required locales missing' => missing - missing_locales,
        'undeclared extra locales' => extra - extra_locales,
        'missing_locales names locales that are present' => missing_locales - missing,
        'extra_locales names locales that are no extra' => extra_locales - extra }
        .filter_map { |problem, names| "#{problem}: #{names.to_comma_list}" if names.any? }
    end

    # One pass over all loaded modules, collecting the object_id of everything
    # that appears in any ancestor chain. Identity on purpose: some gems (xpath)
    # define == so loosely that Array#include? reports false positives.
    def applied_module_ids
      ids = Set.new
      # a deprecated constant is a Module that forwards every call to its
      # replacement and warns while doing so - the sweep would print those
      # warnings in every plugin, although it only walks past them
      Rails.application.deprecators.silence do
        ObjectSpace.each_object Module do |mod|
          mod.ancestors.each { |a| ids << a.object_id }
        rescue TypeError, NoMethodError
          next
        end
      end
      ids
    end

    # The patch names a plugin ships on disk, derived from the file names under
    # lib/<plugin>/patches - that is what add_patch is supposed to cover.
    def plugin_patch_names(plugin)
      dir = Rails.root.join "plugins/#{plugin.plugin_id}/lib/#{plugin.plugin_id}/patches"
      return [] unless dir.directory?

      dir.glob('*_patch.rb').map { |f| f.basename('.rb').to_s.delete_suffix('_patch').camelize }
    end

    # Simulates applying a Deface override by modifying the doc in place.
    # Uses actual source_element content to match runtime hash calculations.
    def deface_simulate_override_in_place(doc, override)
      target = doc.css(override.selector).first
      return unless target

      action = override.action.to_sym

      # Range-based actions with closing_selector (see Deface::Actions::Replace/ReplaceContents)
      if override.args[:closing_selector].present? && %i[replace replace_contents].include?(action)
        range = deface_find_range doc, override
        return unless range

        case action
        when :replace
          range.first.before override.source_element.to_s
          range.each(&:remove)
        when :replace_contents
          if range.length == 1
            range.first.children.remove
            range.first.add_child override.source_element.to_s
          else
            range[1..-2].each(&:remove)
            range.first.after override.source_element.to_s
          end
        end
        return
      end

      case action
      when :insert_bottom
        target.add_child override.source_element.to_s
      when :insert_top
        target.prepend_child override.source_element.to_s
      when :insert_after
        target.after override.source_element.to_s
      when :insert_before
        target.before override.source_element.to_s
      when :replace
        target.replace override.source_element.to_s
      when :replace_contents
        target.inner_html = override.source_element.to_s
      when :remove
        target.remove
      when :set_attributes, :add_to_attributes, :remove_from_attributes
        # Attribute actions don't affect element content/hash, skip
        nil
      end
    end

    # Finds all nodes in a range from start selector to closing_selector,
    # replicating Deface::Matchers::Range#select_endpoints and #select_range
    def deface_find_range(doc, override)
      start_el = doc.css(override.selector).first
      return unless start_el

      end_css = "#{override.selector} ~ #{override.args[:closing_selector]}"
      end_el = start_el.parent ? start_el.parent.css(end_css).first : doc.css(end_css).first
      return unless end_el

      range = []
      node = start_el
      while node
        range << node
        break if node == end_el

        node = node.next
      end
      range
    end

    # Overrides may target plugin templates as well, so every view path is searched,
    # not only the one of redmine core.
    def deface_resolve_template_path(virtual_path)
      ActionController::Base.view_paths
                            .map(&:to_s)
                            .flat_map { |root| ["#{root}/#{virtual_path}.html.erb", "#{root}/#{virtual_path}.html.slim"] }
                            .find { |path| File.exist? path }
    end
  end
end
