# frozen_string_literal: true

module DashboardsHelper
  # Builder::XmlMarkup writes a Hash as attributes of the tag, so XML gets the
  # settings as elements and lists as values, while JSON nests them as they are.
  # Asked through the class: the XML builder turns any method call into a tag.
  def api_block_settings(api, settings)
    return api.settings settings unless Redmine::Views::Builders::Xml === ApiExtensions.builder(api) # rubocop:disable Style/CaseEquality

    xml_api_value api, :settings, settings
  end

  def xml_api_value(api, name, value)
    case value
    when Hash then api.tag!(name) { value.each { |key, item| xml_api_value api, key, item } }
    when Array then api.tag!(name, type: 'array') { value.each { |item| xml_api_value api, :value, item } }
    else api.tag! name, value
    end
  end

  def dashboard_async_cache(dashboard, block, async, settings, &)
    cache(render_async_cache_key(_dashboard_async_blocks_path(@project, dashboard.async_params(block, async, settings))),
          expires_in: async[:cache_expires_in] || DashboardContent::RENDER_ASYNC_CACHE_EXPIRES_IN,
          skip_digest: true, &)
  end

  # Path the async block content is loaded from. After editing an entry of a query list block,
  # the dashboard is opened with refresh (see query_list_back_url_tag): the cached block is
  # dropped, otherwise it still shows the old values until it expires. The path stays the same,
  # so the block is cached again under its regular key and auto refresh polling uses the cache.
  def dashboard_async_block_path(dashboard, block, async, settings)
    path = _dashboard_async_blocks_path @project, dashboard.async_params(block, async, settings)
    controller.expire_fragment render_async_cache_key(path) if params[:refresh].present? && async[:query_block]
    path
  end

  # Returns the unique list of additionals_library_load keys required by all
  # blocks in the dashboard's current layout. Each block declares what it
  # needs explicitly via `:libraries` (top-level or under `:async`).
  # If the layout is editable, all addable blocks count, because blocks added
  # without a page reload cannot load their libraries themselves.
  def dashboard_required_libraries(dashboard)
    return [] unless dashboard

    libs = dashboard_library_blocks(dashboard).flat_map { |dashboard_block| block_libraries dashboard_block }
    libs.uniq!
    libs
  end

  def block_libraries(dashboard_block)
    libs = Array dashboard_block.async&.dig(:libraries)
    # The field of a list, see dashboard_block_setting_field
    libs += [:select_fields] if dashboard_block.settings_definitions.any? { |_key, setting| setting[:type] == :list && !setting[:field] }
    libs
  end

  def dashboard_sidebar?(dashboard, params)
    if params['enable_sidebar'].blank?
      if dashboard.blank?
        # defaults without dashboard
        !@project.nil?
      else
        dashboard.enable_sidebar?
      end
    else
      RedminePluginKit.true? params['enable_sidebar']
    end
  end

  # Title of a page showing dashboards: its label, and for a dashboard with
  # exposed name also the name, the label then leading back to the default
  # dashboard of the page
  def dashboard_page_title(label, dashboard, project = nil)
    return label unless dashboard&.name_exposed?

    default_dashboard = Dashboard.default dashboard.dashboard_type, project, User.current, ''
    label = dashboard_link default_dashboard, project, name: label if default_dashboard && default_dashboard.id != dashboard.id
    safe_join [label, dashboard.name], Additionals::LIST_SEPARATOR
  end

  def dashboard_css_classes(dashboard)
    classes = ['dashboard', dashboard.dashboard_type.underscore, "dashboard-#{dashboard.id}"]
    safe_join classes, ' '
  end

  def sidebar_dashboards(dashboard, project = nil)
    scope = Dashboard.visible.includes [:author]

    scope = if project.present?
              scope = scope.project_only
              scope.where(project_id: project.id)
                   .or(scope.where(project_id: nil))
            else
              scope.where dashboard_type: dashboard.dashboard_type
            end

    scope.sorted.to_a
  end

  def render_dashboard_actionlist(active_dashboard, project = nil)
    dashboards = sidebar_dashboards active_dashboard, project
    base_css = 'icon icon-dashboard'
    out = []

    dashboards.select!(&:public?) unless User.current.allowed_to? :save_dashboards, project, global: true
    dashboards.each do |dashboard|
      css_class = base_css
      dashboard_name = "#{l :label_dashboard}: #{dashboard.name}"
      out << if dashboard.id == active_dashboard.id
               link_to_function svg_icon_tag('dashboard', label: dashboard_name, css_class: 'disabled'),
                                '',
                                class: "#{base_css} disabled"
             else
               dashboard_link dashboard, project,
                              class: css_class,
                              title: l(:label_change_to_dashboard),
                              name: svg_icon_tag('dashboard', label: dashboard_name)
             end
    end

    safe_join out
  end

  def render_sidebar_dashboards(dashboard, project = nil)
    dashboards = sidebar_dashboards dashboard, project
    out = [dashboard_links(l(:label_my_dashboard_plural),
                           dashboard,
                           User.current.allowed_to?(:save_dashboards, project, global: true) ? dashboards.select(&:private?) : [],
                           project),
           dashboard_links(l(:label_shared_dashboard_plural),
                           dashboard,
                           dashboards.select(&:public?),
                           project)]

    out << dashboard_info(dashboard) if dashboard.name_exposed?

    safe_join out
  end

  def dashboard_info(dashboard)
    tag.div class: 'active-dashboards' do
      out = [tag.h3(l(:label_active_dashboard)),
             tag.ul do
               concat tag.li "#{l :field_name}: #{dashboard.name}"
               concat tag.li safe_join([l(:field_author), link_to_user(dashboard.author)], ': ')
               concat tag.li "#{l :field_created_on}: #{format_time dashboard.created_at}"
               concat tag.li "#{l :field_updated_on}: #{format_time dashboard.updated_at}"
             end]

      if dashboard.description.present?
        out << tag.div(textilizable(dashboard, :description, inline_attachments: false),
                       class: 'dashboard-description')
      end

      safe_join out
    end
  end

  def dashboard_links(title, active_dashboard, dashboards, project)
    return '' unless dashboards.any?

    tag.h3(title, class: 'dashboards') +
      tag.ul(class: 'dashboards') do
        dashboards.each do |dashboard|
          selected = dashboard.id == if params[:dashboard_id].present?
                                       params[:dashboard_id].to_i
                                     else
                                       active_dashboard.id
                                     end

          css = +'dashboard'
          css << ' selected' if selected
          li_class = nil

          link = [dashboard_link(dashboard, project, class: css)]
          if dashboard.system_default?
            link << if dashboard.project_id.nil?
                      li_class = 'global'
                      svg_icon_tag 'cube',
                                   wrapper: :span,
                                   wrapper_title: :field_system_default,
                                   size: 14,
                                   css_class: "suffixed dashboard-system-default #{li_class}"
                    else
                      li_class = 'project'
                      svg_icon_tag 'cube',
                                   wrapper: :span,
                                   wrapper_title: :field_project_system_default,
                                   size: 14,
                                   css_class: "suffixed dashboard-system-default #{li_class}"
                    end
          end

          concat tag.li safe_join(link), class: li_class
        end
      end
  end

  def dashboard_link(dashboard, project, **options)
    if options[:title].blank? && dashboard.public?
      author = if dashboard.author_id == User.current.id
                 l :label_me
               else
                 dashboard.author
               end
      options[:title] = l :label_dashboard_author, name: author
    end

    name = options.delete(:name) || dashboard.name
    link_to name, dashboard_link_path(project, dashboard), options
  end

  def sidebar_action_toggle(enabled, dashboard, project = nil)
    return unless dashboard

    if enabled
      link_to sprite_icon('chevrons-right', l(:label_disable_sidebar)),
              dashboard_link_path(project, dashboard, enable_sidebar: 0),
              class: 'icon icon-sidebar'
    else
      link_to sprite_icon('chevrons-left', l(:label_enable_sidebar)),
              dashboard_link_path(project, dashboard, enable_sidebar: 1),
              class: 'icon icon-sidebar'
    end
  end

  def delete_dashboard_link(url, dashboard)
    options = { class: +'icon icon-del' }
    if dashboard.locked?
      options[:title] = l :label_dashboard_lock_is_active
      options[:class] << ' disabled'
      url = '#'
    else
      options[:method] = :delete
      options[:data] = { confirm: l(:text_are_you_sure) }
    end

    link_to sprite_icon('del', entity_headline(object_name: :label_dashboard, type: :delete)), url, options
  end

  # Locks or unlocks the dashboard, an entry of its actions menu
  def dashboard_lock_link(dashboard, project = nil)
    if dashboard.locked?
      link_to svg_icon_tag('unlock', label: :label_dashboard_unlock, plugin: ''),
              dashboard_lock_action_path(dashboard, project, unlock: true),
              data: { confirm: l(:text_dashboard_unlock_confirmation) }, method: :put, class: 'icon icon-unlock'
    else
      link_to svg_icon_tag('lock', label: :label_dashboard_lock, plugin: ''),
              dashboard_lock_action_path(dashboard, project, unlock: false),
              data: { confirm: l(:text_dashboard_lock_confirmation) }, method: :put, class: 'icon icon-lock'
    end
  end

  # The lock shown on a locked dashboard, a click unlocks it like the entry
  # of the actions menu
  def dashboard_locked_icon(dashboard, project = nil)
    link_to svg_icon_tag('lock', plugin: ''), dashboard_lock_action_path(dashboard, project, unlock: true),
            data: { confirm: l(:text_dashboard_unlock_confirmation) }, method: :put,
            class: 'dashboard-locked', title: l(:label_dashboard_unlock_by_click)
  end

  def dashboard_lock_action_path(dashboard, project, unlock:)
    if project
      unlock ? unlock_project_dashboard_path(project, dashboard) : lock_project_dashboard_path(project, dashboard)
    else
      unlock ? unlock_dashboard_path(dashboard) : lock_dashboard_path(dashboard)
    end
  end

  # Returns the select tag used to add or remove a block
  #
  # The change is routed straight to the surrounding form's `remote-form`
  # controller. A jQuery `$('#block-form').submit()` would not work here: jQuery
  # triggers its own handlers and then calls the native `form.submit()`, which
  # never emits a submit event, so the Stimulus action would be skipped and the
  # block would be added through a full page reload instead of AJAX.
  def dashboard_block_select_tag(dashboard)
    blocks_in_use = dashboard.layout.values.flatten
    options = tag.option "<< #{l :label_add_dashboard_block} >>", value: ''
    dashboard.content.block_options(blocks_in_use).each do |label, block|
      options << tag.option(label, value: block, disabled: block.blank?)
    end
    select_tag 'block',
               options,
               id: 'block-select',
               class: 'dashboard-block-select',
               data: { action: 'change->remote-form#submit' }
  end

  # Renders all dashboard groups as block-receivers. Empty groups are skipped
  # in read-only layouts (not sortable) to avoid whitespace: full-width groups
  # (top/bottom) individually, and the 50% columns (left/right) only when BOTH
  # are empty, so a lone column never stretches to full width. While sortable,
  # nothing is skipped because drag & drop needs the receivers as drop targets.
  # See GitHub #112.
  def render_dashboard_groups(dashboard, can_sort:)
    rendered = dashboard.available_groups.index_with do |group|
      render_dashboard_blocks dashboard.layout[group], dashboard
    end
    columns_blank = dashboard.content.column_groups.all? { |group| rendered[group].blank? }

    groups = dashboard.available_groups.filter_map do |group|
      blocks_html = rendered[group]
      next if blocks_html.blank? && !can_sort &&
              (dashboard.content.full_width_group?(group) || columns_blank)

      tag.div blocks_html, id: "list-#{group}", class: "block-receiver splitcontent#{group}", data: dashboard_sort_data(can_sort)
    end

    safe_join groups
  end

  # The groups of a sortable layout exchange their blocks by drag and drop
  def dashboard_sort_data(can_sort)
    return {} unless can_sort

    { controller: 'additionals-sortable', additionals_sortable_group_value: 'dashboard' }
  end

  # Renders the blocks
  def render_dashboard_blocks(blocks, dashboard, _options = {})
    s = ''.html_safe

    if blocks.present?
      blocks.each do |block|
        s << render_dashboard_block(block, dashboard).to_s
      end
    end
    s
  end

  # Renders a single block
  def render_dashboard_block(block, dashboard, overwritten_settings = {})
    unless dashboard.content.find_block block
      Rails.logger.debug { "Unknown block \"#{block}\" found in #{dashboard.name} (id=#{dashboard.id})" }
      return
    end

    settings = dashboard.layout_settings block
    settings = settings.merge overwritten_settings if overwritten_settings.present?
    partial_locals = build_dashboard_partial_locals block, settings, dashboard
    dashboard_block = partial_locals[:dashboard_block]

    content = render_dashboard_block_content block, dashboard_block, dashboard, partial_locals
    return if content.blank?

    # Above the content, where it opens below the settings icon
    content = safe_join [dashboard_block_settings_form(block, dashboard_block, dashboard, partial_locals), content]

    if dashboard.layout_editable?
      icons = dashboard_block_contextual_links dashboard_block
      # A new block has its settings form open, closing it would leave it empty
      unless dashboard_block.no_settings? || dashboard_block.new_block?
        icons << link_to_function(sprite_icon('settings', l(:label_options)),
                                  "$('##{block}-settings').toggle()",
                                  class: 'icon-only icon-settings',
                                  title: l(:label_options))
      end
      if dashboard_block.async
        icons << svg_icon_tag('warning',
                              plugin: '',
                              wrapper: :span,
                              wrapper_class: 'icon-only',
                              wrapper_title: dashboard_block_sync_info(dashboard_block))
      end
      # Same handle icon as core on My page: arrows-move since Redmine 7.1 (https://www.redmine.org/issues/44436)
      # TODO(Redmine 7.0 EOL): use arrows-move directly
      move_icon = AdditionalsIcon.core?('arrows-move') ? 'arrows-move' : 'reorder'
      icons << tag.span(sprite_icon(move_icon, ''), class: 'icon-only icon-sort-handle sort-handle', title: l(:button_move))
      icons << remote_delete_link(_remove_block_dashboard_path(@project, dashboard, block:),
                                  method: :post,
                                  class: 'icon-only icon-close',
                                  title: l(:button_delete))

      content = tag.div(safe_join(icons), class: 'contextual') + content
    end

    tag.div content, class: "mypage-box dashboard-block block-#{dashboard_block.block_id}", id: "block-#{block}"
  end

  # The links of a block for editors of the dashboard, next to its settings
  # icon (DashboardBlocks::Base#contextual_links)
  def dashboard_block_contextual_links(dashboard_block)
    dashboard_block.contextual_links.map do |link|
      link_to sprite_icon(link[:icon], link[:label]), link[:url], class: "icon-only icon-#{link[:icon]}", title: link[:label]
    end
  end

  # Locals of the partials of a block: dashboard_block is the block with the
  # settings, async its options if it loads after the page
  def build_dashboard_partial_locals(block, settings, dashboard)
    dashboard_block = dashboard.content.dashboard_block(block, settings:, dashboard:)
    partial_locals = { dashboard:, settings:, dashboard_block:, block:, user: User.current }
    async = dashboard_block.async
    partial_locals[:async] = async if async
    partial_locals
  end

  def render_async_options(settings, async)
    options = {}
    if RedminePluginKit.true? settings[:auto_refresh]
      options[:interval] = (async[:cache_expires_in] || DashboardContent::RENDER_ASYNC_CACHE_EXPIRES_IN) * 1000
    end

    min_height = resolve_async_min_height settings, async
    options[:min_height] = min_height if min_height

    # Lazy is opt-in per block, NOT default-on for all async blocks. Reasons
    # (so future-you does not flip this to true thinking it is a free win):
    #
    # 1. Polling blocks (with :interval) need to fetch immediately and keep
    #    polling regardless of viewport -- lazy would defeat auto-refresh.
    # 2. Toggle blocks (with :toggle) load on a click trigger, lazy would
    #    short-circuit that interaction.
    # 3. Lazy needs a meaningful min-height on the skeleton, otherwise the
    #    ~96 px placeholders stack inside the IntersectionObserver's 200 px
    #    rootMargin and all blocks trigger at initial load -- lazy gains
    #    nothing. min-height in turn needs a :data_check_class for the cheap
    #    EXISTS pre-check, and not every block has one.
    # 4. Print mode (Cmd+P): lazy blocks outside the viewport are missing
    #    from the print output. A beforeprint hook to force-load them is a
    #    follow-up, until then lazy is print-hostile.
    # 5. UX trade-off: lazy saves initial requests but costs visible loading
    #    when the user scrolls. Worth it on long data dashboards, friction
    #    on compact overview dashboards -- per-block decision.
    #
    # Query blocks are the explicit exception (set in build_dashboard_partial_locals)
    # because they typically render the largest data sets.
    options[:lazy] = true if async[:lazy]

    options
  end

  # Determines a min-height (px) for the async placeholder so the lazy
  # observer can see the final layout before content loads.
  # Returns nil when no data is expected — the placeholder stays small
  # and rendering follows the natural content height (e.g. "no data" text).
  def resolve_async_min_height(settings, async)
    chart = data_check_chart async
    return chart.chart_height if chart

    query_min_height = query_block_min_height settings, async
    return query_min_height if query_min_height

    case async[:min_height]
    when Integer
      async[:min_height]
    when Proc
      async[:min_height].call @project, settings
    end
  end

  # The chart class of the block when it has data for the project, otherwise
  # nil. DashboardBlocks::Base#async has resolved it and made sure it is a chart.
  def data_check_chart(async)
    klass = async[:data_check_class]
    return unless klass

    klass if klass.chart_data_present? project: @project
  end

  def query_block_min_height(settings, async)
    qb = async[:query_block]
    return unless qb && settings[:query_id].present?

    query = qb[:class].visible.find_by id: settings[:query_id]
    return unless query

    query.project = @project if qb[:with_project] && @project
    count_query = -> { query.send qb[:count_method] || 'query_count' }
    # A savepoint keeps a surrounding transaction usable if the query fails,
    # PostgreSQL rejects every further statement of an aborted transaction.
    # Without one, e.g. a page request, no transaction is needed.
    count = if ActiveRecord::Base.connection.transaction_open?
              ActiveRecord::Base.transaction(requires_new: true) { count_query.call }
            else
              count_query.call
            end
    250 if count.to_i.positive?
  # A query whose SQL fails, e.g. with a filter of a plugin that is not
  # installed, must not break the page: the block shows the error when it loads
  rescue ActiveRecord::StatementInvalid => e
    Rails.logger.warn { "[additionals] query #{settings[:query_id]} of a dashboard block failed: #{e.message}" }
    nil
  end

  def dashboard_query_list_block_title(query, query_block, project)
    title = []
    title << query.project if project.nil? && query.project
    title << query_block[:label]

    title << if query_block[:with_project]
               link_to query.name, send(query_block[:link_helper], project, query.as_params)
             else
               link_to query.name, send(query_block[:link_helper], query.as_params)
             end

    safe_join title, Additionals::LIST_SEPARATOR
  end

  def dashboard_query_list_block_alerts(dashboard, query, dashboard_block)
    return if dashboard.visibility == Dashboard::VISIBILITY_PRIVATE

    title = if query.visibility == Query::VISIBILITY_PRIVATE
              l :alert_only_visible_by_yourself
            elsif dashboard_block.admin_only?
              l :alert_only_visible_by_admins
            end

    return unless title

    svg_icon_tag('details',
                 wrapper: :span,
                 wrapper_title: title,
                 css_class: 'suffixed')
  end

  def render_legacy_left_block(_block, _dashboard_block, _dashboard)
    if @project
      call_hook :view_projects_show_left, project: @project
    else
      call_hook :view_welcome_index_left
    end
  end

  def render_legacy_right_block(_block, _dashboard_block, _dashboard)
    if @project
      call_hook :view_projects_show_right, project: @project
    else
      call_hook :view_welcome_index_right
    end
  end

  def render_documents_block(_block, dashboard_block, _dashboard)
    render 'dashboards/blocks/documents', documents: dashboard_block.data
  end

  def render_news_block(_block, dashboard_block, dashboard)
    render 'dashboards/blocks/news', news: dashboard_block.data, with_subprojects: dashboard_block.with_subprojects,
                                     content_project_id: dashboard.content_project&.id
  end

  def render_my_spent_time_block(_block, dashboard_block, _dashboard)
    render 'dashboards/blocks/my_spent_time', dashboard_block:, spent_time: dashboard_block.data
  end

  def dashboard_feed_title(dashboard_block)
    dashboard_block.title.presence || dashboard_block.label
  end

  # Errors of block settings, each named by its setting
  def dashboard_block_settings_error_messages(dashboard, block, errors)
    schema = dashboard.content.block_settings block, stored: dashboard.layout_settings(block)
    errors.flat_map do |key, messages|
      messages.map { |message| "#{schema.label_for key} #{message}" }
    end
  end

  # Fields of the settings form of a block, built from its declared settings
  # as programs read them, with the existing settings fields. An own form of a
  # block can leave out settings (except) and add fields of its own (block).
  def dashboard_block_settings_fields(dashboard_block, block, except: [], &)
    schema = dashboard_block.settings_schema
    definitions = dashboard_block.declared_settings
    # A setting left out keeps its stored value
    form_fields = dashboard_block.settings_form_fields.reject { |setting| except.include? setting[:key] }
    fields = form_fields.map do |setting|
      tag_name = "settings[#{block}][#{setting[:key]}]"
      partial = definitions.dig(setting[:key], :field) || ('dashboards/settings/secret' if setting[:secret])
      field = if setting[:values] == []
                dashboard_block_setting_without_values setting, tag_name
              elsif partial
                render partial, setting:, value: schema[setting[:key]], tag_name:, dashboard_block:
              else
                dashboard_block_setting_field setting, schema[setting[:key]], tag_name
              end
      field = safe_join [field, tag.em(setting[:description], class: 'info')] if setting[:description]
      dashboard_block_setting_wrapper field, setting, block, schema, wide: definitions.dig(setting[:key], :wide)
    end
    fields << capture(&) if block_given?
    tag.div safe_join(fields), class: 'box tabular settings',
                               data: { controller: 'additionals-settings-dependency',
                                       action: 'change->additionals-settings-dependency#update' }
  end

  # The paragraph of a field (a wide field has none), with the settings it
  # depends on in the open form (see additionals_settings_dependency_controller):
  # shown with a checkbox or with values of a select (shown_with), reset by a
  # change of another field (reset_by)
  def dashboard_block_setting_wrapper(field, setting, block, schema, wide:)
    data = {}
    data[:reset_by] = "settings_#{block}_#{setting[:reset_by]}" if setting[:reset_by]
    shown_with = setting[:shown_with]
    if shown_with.is_a? Hash
      key, values = shown_with.first
      data[:shown_with] = "settings_#{block}_#{key}"
      data[:shown_values] = Array(values).map(&:to_s).to_json
      hidden = Array(values).map(&:to_s).exclude? schema[key].to_s
    elsif shown_with
      data[:shown_with] = "settings_#{block}_#{shown_with}"
      hidden = !schema[shown_with]
    end
    return field if wide && data.empty?

    content_tag wide ? :div : :p, field, data:, class: ('hidden' if hidden)
  end

  # Cancel closes the settings form, a new block (see DashboardBlocks::Base#new_block?)
  # is removed again instead, without asking: nothing was set up.
  def dashboard_block_settings_cancel_link(dashboard, block, new_block:)
    return link_to_function l(:button_cancel), "$('##{block}-settings').toggle()" unless new_block

    link_to l(:button_cancel), _remove_block_dashboard_path(@project, dashboard, block:),
            data: { controller: 'remote-form', action: 'click->remote-form#click', remote_method: 'post' }
  end

  # leading: options between the blank one and the queries
  def options_for_query_select(klass, project, selected = nil, leading: nil)
    # sidebar_queries cannot be used, it includes the queries of subclasses
    queries = DashboardContent.selectable_queries(klass, project).to_a

    safe_join [tag.option, leading, options_from_collection_for_select(queries, :id, :name, selected)].compact
  end

  private

  def dashboard_library_blocks(dashboard)
    return dashboard.content.available_blocks.values if dashboard.layout_editable?

    block_ids = dashboard.layout.values.flatten
    block_ids.uniq!
    block_ids.filter_map { |id| dashboard.content.find_block id }
  end

  def dashboard_block_sync_info(dashboard_block)
    sec = dashboard_block.async[:cache_expires_in].presence || DashboardContent::RENDER_ASYNC_CACHE_EXPIRES_IN
    if sec < 60
      l :label_dashboard_block_info_async, time: l(:seconds, sec)
    else
      l :label_dashboard_block_info_async, time: distance_of_time_in_words(sec)
    end
  end

  # The field of a declared setting, by its type
  def dashboard_block_setting_field(setting, value, tag_name)
    key = setting[:key]
    options = { tag_name:, label: setting[:label], required: setting[:required] }
    case setting[:type]
    when :boolean
      additionals_settings_checkbox key, active_value: value, **options
    when :integer, :float
      additionals_settings_numberfield key, value:, min: setting[:min], max: setting[:max],
                                            step: setting[:type] == :float ? 'any' : nil, **options
    when :string
      additionals_settings_textfield key, value:, placeholder: setting[:placeholder], **options
    when :date
      additionals_settings_datefield key, value:, min: setting[:min], max: setting[:max], **options
    when :text
      additionals_settings_textarea key, value:, placeholder: setting[:placeholder], **options
    when :enum
      # Without a default the choice is the user's, a required one cannot be
      # sent blank
      additionals_settings_select key, options_for_select(offered_setting_values(setting, value), value),
                                  include_blank: setting[:default].nil?, **options
    when :list
      name = "#{tag_name}[]"
      safe_join [label_tag(name, additionals_settings_label(key, options)),
                 additionals_select_tag(name, options_for_select(offered_setting_values(setting, value), value),
                                        multiple: true, renderer: setting[:renderer])]
    else
      raise ArgumentError, "No settings field for #{key} of type #{setting[:type]}, the block needs a field for it"
    end
  end

  # A required choice without anything to choose, e.g. a query select without
  # saved queries: shown disabled, so the form tells why it cannot be saved
  def dashboard_block_setting_without_values(setting, tag_name)
    select = additionals_settings_select setting[:key], '', tag_name:, label: setting[:label], required: true, disabled: true
    safe_join [select, tag.em(l(:label_no_data), class: 'info')]
  end

  # The values a form offers, and the current one even if no longer offered.
  # A stored value the editor cannot choose, e.g. a private query of another
  # user, stays as an option without its name, so saving keeps it. Marked like
  # the special entries of core (<< me >>).
  def offered_setting_values(setting, value)
    raise ArgumentError, "No values for #{setting[:key]}, the block needs a field for it" if setting[:values].nil?

    values = setting[:values]
    if setting[:offered]
      values = values.select { |entry| setting[:offered].include?(entry[:value]) || Array(value).include?(entry[:value]) }
    end
    kept = Array(value).map(&:to_s).compact_blank - setting[:values].pluck(:value)
    values.map { |entry| [entry[:label], entry[:value]] } + kept.map { |stored| ["<< #{l :label_setting_value_not_visible} >>", stored] }
  end

  # The settings form of a block rendered with the page, built or its own
  # (settings_partial), async blocks have it in dashboards/blocks/async.
  # Without its required settings, e.g. a new block, it is open below the name
  # of the block.
  def dashboard_block_settings_form(block, dashboard_block, dashboard, partial_locals)
    return if dashboard_block.async || dashboard_block.no_settings? || !dashboard.layout_editable?

    hidden = dashboard_block.settings_schema.valid?
    render 'dashboards/blocks/settings_form', dashboard:, block:, dashboard_block:, hidden:, named: !hidden,
                                              new_block: dashboard_block.new_block?,
                                              fields_partial: dashboard_block.settings_partial,
                                              fields_locals: partial_locals
  end

  # Renders the content of a block: loaded after the page, its own partial or
  # a render_<block>_block helper
  def render_dashboard_block_content(block, dashboard_block, dashboard, partial_locals)
    partial = dashboard_block.partial

    if dashboard_block.async
      render 'dashboards/blocks/async', partial_locals
    elsif partial
      begin
        render partial, partial_locals
      rescue ActionView::MissingTemplate
        Rails.logger.warn "Partial \"#{partial}\" missing for block \"#{block}\" found in #{dashboard.name} (id=#{dashboard.id})"
        nil
      end
    else
      send :"render_#{dashboard_block.block_id}_block", block, dashboard_block, dashboard
    end
  end

  def recently_used_dashboard_save(dashboard, project = nil)
    user = User.current
    dashboard_type = dashboard.dashboard_type
    recently_id = user.pref.recently_used_dashboard dashboard_type, project
    return if recently_id == dashboard.id || user.anonymous?

    if dashboard_type == DashboardContentProject::TYPE_NAME
      user.pref.recently_used_dashboards[dashboard_type] = {} if user.pref.recently_used_dashboards[dashboard_type].nil?
      user.pref.recently_used_dashboards[dashboard_type][project.id] = dashboard.id
    else
      user.pref.recently_used_dashboards[dashboard_type] = dashboard.id
    end

    user.pref.save!
  end
end
