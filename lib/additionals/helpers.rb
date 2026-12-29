# frozen_string_literal: true

module Additionals
  module Helpers
    # Extends the helper of redmine_plugin_kit, link_to_url uses it as well: an address
    # Redmine would not link in formatted text is shown without a link.
    def link_to_external(name, link, **)
      return name if link.is_a?(String) && !Additionals.safe_link_url?(link)

      super
    end

    # One link for a whole issue line, subject included.
    #
    # Core's link_to_issue appends the subject *after* the link, so the issue's
    # state classes reach its number alone: a.issue.closed then strikes through
    # "#123" and leaves the subject untouched. Wherever one line stands for one
    # issue - a card list, a dashboard block, a tab list - the subject belongs
    # inside the link, so core's own styling covers the whole entry and no plugin
    # needs a stylesheet of its own for it.
    #
    # @param issue [Issue] the issue to link to
    # @param tracker [Boolean] put the tracker name in front of the number
    # @param truncate [Integer, nil] shorten the subject to this many characters
    def link_to_issue_with_subject(issue, tracker: false, truncate: nil)
      subject = truncate ? issue.subject.truncate(truncate) : issue.subject
      shortened = subject != issue.subject
      text = +''
      text << "#{issue.tracker} " if tracker
      text << "##{issue.id}: #{subject}"

      link_to text,
              issue_path(issue),
              class: issue.css_classes,
              title: (issue.subject if shortened)
    end

    # Data attributes of an element with a tooltip of HTML (additionals_tooltip.js),
    # e.g. tag.span(hours, data: tooltip_html_data(render('week'), css_class: 'week-tooltip')).
    # The HTML goes into the attribute as a plain String, which Rails escapes:
    # a safe buffer would go in as it is, the browser would decode it and text
    # escaped in it would become HTML of the tooltip.
    #
    # @param html [ActiveSupport::SafeBuffer] the content, escaped by the server
    # @param css_class [String, nil] classes of the tooltip
    # @param follow [Boolean] the tooltip follows the pointer
    def tooltip_html_data(html, css_class: nil, follow: false)
      data = { tooltip_html: String.new(html) }
      data[:tooltip_class] = css_class if css_class
      data[:tooltip_follow] = '' if follow
      data
    end

    # Placeholder for a macro whose record the current user cannot see.
    #
    # Used alike for a record that does not exist and one that is not visible,
    # so the page gives away neither its name nor whether the id exists.
    # Returning nil instead makes core print the raw macro call, which looks
    # like a broken page to somebody who merely lacks access.
    #
    # @param label [Symbol, String] what the macro refers to, e.g. :label_user
    def macro_not_available(label)
      name = label.is_a?(Symbol) ? l(label) : label
      tag.span l(:label_macro_not_available, name:), class: 'macro-not-available'
    end

    # Renders a list macro (see Additionals::FieldList) as html.
    #
    # The lines may use wiki syntax and macros, so the generated text goes
    # through the formatter once, like the core collapse macro does - and a
    # line may hold a list again. Nesting is limited and a template page may
    # not list itself, like the core include macro refuses a circular
    # inclusion.
    #
    # @param list [Additionals::FieldList]
    # @param obj [Object] the object the macro was called for
    # @param css_class [String] class of the surrounding div
    def render_field_list(list, obj, css_class:)
      with_field_list_nesting list.template_page do
        wiki_text = list.to_wiki_text limit: Additionals::FieldList::MAX_ENTRIES - @additionals_field_list_lines
        @additionals_field_list_lines += list.line_count
        next tag.div l(:label_no_data), class: "#{css_class} no_entries" if wiki_text.blank?

        html = textilizable wiki_text, object: obj, headings: false
        html = list.mark_list html if list.marked?

        tag.div html, class: css_class
      end
    rescue Additionals::FieldList::NotAvailable
      macro_not_available :label_wiki_page
    end

    def link_to_query_filter(url, title:)
      link_to svg_icon_tag('filter', label: :button_filter),
              url,
              title: title.is_a?(Symbol) ? l(title) : title,
              class: 'icon-only icon-list'
    end

    # Heading of a page within the extended settings as Redmine heads a wiki
    # page: the way back (Administration » Extended settings » topic » tile) as small
    # breadcrumb above, the title of the page as heading
    def extended_settings_title(plugin = nil, key = nil, *titles)
      tile = SettingsTiles.find plugin, key if plugin
      parts = [[l(:label_administration), admin_path], [l(:label_extended_settings), extended_settings_path]]
      if tile
        parts << [SettingsTiles.topic_label(tile.topic), extended_settings_path(topic: tile.topic)]
        parts << [SettingsTiles.label(tile), extended_setting_path(tile.plugin, tile.key)]
      end
      parts.concat titles.zip
      title, = parts.pop
      safe_join [breadcrumb(parts.map { |name, url| link_to name, url }), tag.h2(title)]
    end

    def render_breadcrumb(items)
      cnt = items.length
      titles = items.each_with_index.map do |item, index|
        css_classes = +'breadcrumb-item'
        css_classes << ' with-list-seperator' if index < cnt - 1

        tag.span item, class: css_classes
      end

      safe_join titles
    end

    # Renders wiki pages grouped by the day of their last change.
    #
    # Shared by the recently_updated macro and by plugins that render the same
    # list elsewhere, so it looks the same wherever it is used.
    #
    # @param pages [Enumerable<WikiPage>] pages, already ordered by change date
    # @param title [String, nil] heading above the list, omitted if blank
    # @return [String] empty string if there is nothing to show
    def render_recently_updated_wiki_pages(pages, title: nil)
      grouped_pages = pages.group_by { |page| page.content.updated_on.to_date }
      return '' if grouped_pages.empty?

      content = []
      content << tag.h3(title) if title.present?
      content += grouped_pages.flat_map do |date, date_pages|
        [tag.strong(format_date(date)), render_recently_updated_wiki_page_group(date_pages)]
      end

      tag.div safe_join(content), class: 'recently-updated'
    end

    def entity_headline(object_name:, type:, capitalize: true, obj: nil) # rubocop: disable Lint/UnusedMethodArgument
      object_name = l object_name if object_name.is_a? Symbol

      headline = l("button_#{type}_object", object_name:)
      headline.capitalize! if capitalize
      headline
    end

    def entry_page_title(name, obj: nil, obj_link: nil, query: nil, icon_name: nil, icon_plugin: 'additionals', icon_sprite: nil)
      items = []
      case obj
      when Issue
        items << link_to(h("#{obj.subject} ##{obj.id}"),
                         issue_path(obj),
                         class: obj.css_classes)
      when User
        items << user_with_avatar(obj, no_link: true, size: 50)
      else
        items << obj_link if obj_link
      end

      items << (name.is_a?(Symbol) ? l(name) : name)
      items << h(query.name) if query && !query.new_record?

      page_title = []
      page_title << svg_icon_tag(icon_name, css_class: 'icon-padding', size: 24, plugin: icon_plugin, sprite: icon_sprite) if icon_name
      page_title << render_breadcrumb(items)

      safe_join page_title
    end

    # Whether a custom value has something to show.
    #
    # A multi value custom field without any value comes as [nil]: that is
    # present? and would render an empty row. Redmine core avoids this by looking
    # at the rendered value (see render_custom_field_values).
    #
    # @param custom_value [CustomValue, CustomFieldValue]
    # @return [Boolean]
    def custom_field_value?(custom_value)
      Array.wrap(custom_value.value).any?(&:present?)
    end

    # Label of an attribute row, as used in the sidebar_attributes lists and
    # wherever a label and a value sit next to each other.
    #
    # A custom field carries its description as tooltip, the same way Redmine does
    # it for the attributes of an issue (see custom_field_name_tag). Rebuilt here
    # instead of calling that helper, because CustomFieldsHelper is only available
    # in some controllers, while this helper is global. As in Redmine, only the
    # name carries the tooltip: issue details give .label a fixed width, which
    # the dotted underline would otherwise span.
    #
    # @param label [String, Symbol, CustomField] text, locale key or custom field
    # @param title [String, nil] tooltip, taken from the custom field if not given
    # @return [String]
    def attribute_label(label, title: nil)
      if label.is_a? CustomField
        title ||= label.description.presence
        label = label.name
      end

      label = l label if label.is_a? Symbol
      label = tag.span label, class: 'field-description', title: title if title.present?

      tag.span safe_join([label, ':']), class: 'label'
    end

    # Number of entries of a back reference with the link to their list, without
    # the link if the user may not open it. In mails and exports the link contains
    # the host: textilizable sets @only_path, but the include macro of Redmine
    # resets it, so mails are recognized by their controller.
    #
    # @param reference [Additionals::BackReferences::Reference]
    # @return [String]
    def link_to_back_reference(reference)
      count = number_with_delimiter reference.count
      return count unless reference.url

      only_path = @only_path != false && !controller.is_a?(ActionMailer::Base)
      link_to safe_join([count, svg_icon_tag('filter')]),
              public_send(reference.url, reference.list_params.merge(only_path:)),
              class: 'icon'
    end

    def label_with_count(label, info, only_positive: false)
      text = label.is_a?(Symbol) ? l(label) : label
      if info.blank? || only_positive && !info.positive?
        text
      else
        safe_join [text, ' (', info, ')']
      end
    end

    def render_query_group_view(query, locals = {})
      return if locals[:group_name].blank?

      render partial: 'queries/additionals_group_view',
             locals: { query: }.merge(locals)
    end

    def render_query_block_columns(query, entry, tr_classes:, with_buttons: false, with_checkbox: true)
      td_colspan = query.inline_columns.size
      td_colspan += 1 if with_buttons

      content = []
      query.block_columns.each do |column|
        next if !(text = column_content column, entry) || text.blank?

        content << tag.tr(class: "#{tr_classes} block-row") do
          tds = []
          tds << tag.td('', class: 'hide') if with_buttons && with_checkbox
          tds << tag.td(colspan: td_colspan, class: "#{column.css_classes} block_column") do
            td_content = []
            td_content << tag.span(column.caption) if query.block_columns.many?
            td_content << text
            safe_join td_content
          end

          safe_join tds
        end
      end

      safe_join content
    end

    def render_query_description(query)
      return unless query.description? && query.persisted?

      tag.div textilizable(query, :description), class: 'query-description'
    end

    # Where the values of a block come from: each saved query with its name
    # linked to its list as the block yields it, and its description if any.
    # A row of the info area below a chart, see .query-source.
    def render_query_sources(queries)
      saved = queries.select { |query| query&.persisted? }
      saved.uniq!(&:id)
      safe_join(saved.map do |query|
        tag.div class: 'query-source' do
          safe_join [tag.div(safe_join([svg_icon_tag('filter', size: 14), "#{l :label_query}:",
                                        link_to(query.name, yield(query))]),
                             class: 'flex-center query-source-name'),
                     query_source_description(query)].compact
        end
      end)
    end

    def live_search_title_info(entity)
      fields = "LiveSearch::#{entity.to_s.classify}".constantize.info_fields
      all_fields = fields.map { |f| "#{f}:term" }.to_comma_list
      l :label_live_search_hints, value: all_fields
    end

    def additionals_title_for_locale(title, lang)
      "#{title}_#{lang}"
    end

    def additionals_titles_for_locale(title)
      languages = [title.to_sym]
      valid_languages.each do |lang|
        languages << additionals_title_for_locale(title, lang).to_sym if lang.to_s.exclude? '-'
      end
      languages
    end

    def additionals_i18n_title(options, title)
      i18n_title = :"#{title}_#{::I18n.locale}"
      if options.key? i18n_title
        options[i18n_title]
      elsif options.key? title
        options[title]
      end
    end

    def memberships_new_issue_project_url(user, memberships, permission = :edit_issues)
      return if memberships.blank?

      project_count = 0
      project_id = nil
      memberships.each do |m|
        project = m.is_a?(Project) ? m : Project.find_by(id: m.project_id)
        next unless User.current.allowed_to?(permission, project) && user.issues_assignable?(project)

        project_count += 1
        break if project_count > 1

        project_id = project.identifier
      end

      return unless project_id

      # if more than one projects available, we do not use project url for a new issue
      if project_count > 1
        if permission == :edit_issues
          new_issue_path 'issue[assigned_to_id]' => user.id, 'issue[project_id]' => project_id
        else
          new_issue_path 'issue[project_id]' => project_id
        end
      elsif permission == :edit_issues
        new_project_issue_path project_id, 'issue[assigned_to_id]' => user.id
      else
        new_project_issue_path project_id
      end
    end

    def autocomplete_select_entries(name, type, option_tags, **options)
      if option_tags.present?
        if option_tags.is_a? ActiveRecord::Relation
          option_tags = options_for_select option_tags.map { |u| [u.name, u.id] }, option_tags.map(&:id)
        elsif !option_tags.is_a?(String)
          # if option_tags is not an array, it should be an object
          option_tags = options_for_select [[option_tags.try(:name), option_tags.try(:id)]], option_tags.try(:id)
        end
      else
        # NOTE: without data select_tag raise error if include_blank is used,
        # e.g. ActionView::Template::Error (no implicit conversion of DbEntry::ActiveRecord_Relation into String)
        option_tags = ''
      end

      ajax_params = options.delete(:ajax_params) || {}
      project = options.delete(:project).presence || @project
      ajax_params[:project_id] = project if project

      additionals_select_tag name, option_tags, url: send(:"#{type}_path", ajax_params), **options
    end

    def project_list_css_classes(project, level)
      classes = [cycle('odd', 'even')]
      classes += project.css_classes.split
      if level.positive?
        classes << 'idnt'
        classes << "idnt-#{level}"
      end
      classes.join ' '
    end

    def addtionals_textarea_cols(text, min: 8, max: 20)
      RedminePluginKit.textarea_cols text, min:, max:
    end

    def format_yes(value, lowercase: false)
      if RedminePluginKit.true? value
        lowercase ? l(:general_text_yes) : l(:general_text_Yes)
      else
        lowercase ? l(:general_text_no) : l(:general_text_No)
      end
    end

    def user_with_avatar(user, no_link: false, css_class: 'additionals-avatar', size: 14, no_link_name: nil)
      return unless user

      if user.type == 'Group'
        if no_link || !AdditionalsPlugin.active_hrm?
          # escaped here: callers use the result as html, also outside of views
          # (name_with_icon of the select field json)
          ERB::Util.html_escape user.name
        else
          link_to_hrm_group user
        end
      else
        s = []
        s << avatar(user, size:, class: css_class)
        s << if no_link
               no_link_name || user.name
             else
               link_to_user user
             end
        safe_join s
      end
    end

    # The menu of an entry: hidden or a menu; with admin: the admin menu
    # instead of hidden, for an entry that is always in a menu
    def options_for_menu_select(active, admin: false)
      first = admin ? [l(:label_admin_menu), 'admin'] : [l(:button_hide), '']
      options_for_select [first, [l(:label_top_menu), 'top'], [l(:label_app_menu), 'app']], active
    end

    def human_float_number(value, precision: 2, separator: '.')
      ActionController::Base.helpers.number_with_precision(value,
                                                           precision:,
                                                           separator:,
                                                           strip_insignificant_zeros: true)
    end

    # On a dashboard the back url leads to the dashboard, with the project of
    # the request if a list leaves it out: the dashboard of a project needs it
    def query_list_back_url_tag(project = nil, params = nil)
      url = if controller_name == 'dashboard_async_blocks' && request.query_parameters.key?('dashboard_id')
              dashboard_link_path project || @project,
                                  Dashboard.find_by(id: request.query_parameters['dashboard_id']),
                                  refresh: 1
            elsif params.nil?
              url_for params: request.query_parameters
            else
              url_for(params:)
            end

      hidden_field_tag 'back_url', url, id: nil
    end

    def render_author_line(entry, created_field: :created_on, updated_field: :updated_on)
      created = entry.send created_field
      updated = entry.send updated_field
      tag.p class: 'author' do
        str = [authoring(created, entry.author)]
        str << '.'
        if created != updated
          str << ' '
          str << l(:label_updated_time, time_tag(updated)).html_safe
          str << '.'
        end
        safe_join str
      end
    end

    def render_label_sum(label, sum)
      name = label.is_a?(Symbol) ? l(label) : label
      # safe_join keeps an html_safe label (e.g. link_to_attachment) intact;
      # a plain string interpolation would drop the html_safe flag and get
      # escaped by the caller (e.g. the entity mailer's attachment list).
      safe_join [name, " (#{sum})"]
    end

    # Attachments to list in an entity notification. On creation (no journal)
    # every attachment is new, so list them all. On update, list only the ones
    # added in this journal - so the notification shows what this change added,
    # not the entity's whole attachment history.
    def entity_mail_attachments(entity, journal)
      # An entity may keep its avatar as an attachment, which is no file of it
      return entity.attachments.reject { |attachment| entity_avatar_attachment? entity, attachment } if journal.nil?

      added_ids = journal.details.filter_map do |detail|
        detail.prop_key.to_i if detail.property == 'attachment' && detail.value.present?
      end
      return [] if added_ids.empty?

      entity.attachments.select { |attachment| added_ids.include? attachment.id }
    end

    def labeled_line(label, value: nil, line_class: nil, label_class: nil, value_class: nil, icon: nil)
      label_text = label.is_a?(Symbol) ? l(label) : label
      label_text = "#{label_text}:"
      label_text = svg_icon_tag(icon, label: label_text) if icon.present?

      line_classes = 'line'
      line_classes = [line_classes, line_class].join(' ') if line_class.present?
      label_classes = 'label'
      label_classes = [label_classes, label_class].join(' ') if label_class.present?
      value_classes = 'value'
      value_classes = [value_classes, value_class].join(' ') if value_class.present?
      tag.div class: line_classes do
        tag.div(label_text, class: label_classes) + tag.div(value, class: value_classes)
      end
    end

    def remove_relation_link_function
      link_to_function sprite_icon('link-break', l(:label_relation_remove), icon_only: true),
                       "$(this).prev('input[type=hidden]').val('1');$(this).parent().hide()",
                       class: 'icon-only icon-link-break link-remove',
                       title: l(:label_relation_remove)
    end

    # Link which reveals a hidden list of {%var%} placeholders. The list is
    # rendered as `em.info.available-variables.toggle-variables` next to it;
    # the handler in additionals.js reveals it and inserts a clicked variable.
    #
    # target names the list by id, which is needed where two of them share a
    # parent - without it the sibling lookup would reveal both.
    def link_to_show_variables(target: nil)
      options = { class: 'show-variables' }
      options[:data] = { 'show-target' => target } if target

      link_to l(:label_show_variables), '#', **options
    end

    # The search field of tiles (additionals-tiles-search controller) with the
    # hint that Enter opens the only match. The element with the controller,
    # the tiles with their labels, groups and the note without a match are
    # the caller's (targets tile, label, group, empty). autofocus only where
    # the search is what the page is for, not in a block of a dashboard.
    def additionals_tiles_search(placeholder:, autofocus: false)
      field = search_field_tag 'tiles_search', nil,
                               class: 'additionals-tiles-search-field livesearch',
                               placeholder:,
                               'aria-label': l(:label_search),
                               autocomplete: 'off',
                               autofocus:,
                               data: { additionals_tiles_search_target: 'input',
                                       action: 'input->additionals-tiles-search#filter ' \
                                               'keydown.enter->additionals-tiles-search#open' }
      # Live region present from the start: a screen reader announces the
      # hint when it shows, not when the region itself appears, as a whole
      # also when only the name changes, and a search without a match
      hint = tag.span 'aria-live': 'polite', 'aria-atomic': true do
        safe_join [tag.span(class: 'additionals-tiles-search-hint', hidden: true,
                            data: { additionals_tiles_search_target: 'hint' }) do
                     safe_join [l(:label_tiles_search_enter_opens), ' ',
                                tag.strong(data: { additionals_tiles_search_target: 'hitName' })]
                   end,
                   tag.span(l(:label_no_data), class: 'hidden-for-sighted', hidden: true,
                                               data: { additionals_tiles_search_target: 'none' })]
      end

      safe_join [tag.div(safe_join([field, hint]), class: 'additionals-tiles-search'),
                 javascript_include_tag('controllers/additionals_tiles_search_controller',
                                        plugin: 'additionals', type: 'module')]
    end

    # The data of a tile of the extended settings for the search: the target,
    # the names of its settings and the terms it does not show. search_only: for
    # a page with other tiles, on which it shows (rendered hidden) only while the
    # search finds it.
    def additionals_settings_tile_search_data(tile, search_only: false)
      { additionals_tiles_search_target: 'tile',
        additionals_tiles_search_settings: tile.search_entries.presence&.to_json,
        additionals_tiles_search_terms: SettingsTiles.search_terms(tile).to_json,
        additionals_tiles_search_only: (true if search_only) }
    end

    private

    # The template pages of the lists being rendered, outermost first; nil
    # for a list without one. Kept on the view, which every nested macro of a
    # page shares.
    def with_field_list_nesting(page)
      stack = (@additionals_field_list_pages ||= [])
      # the limit of a list holds for the list and the lists nested in its
      # lines together: three levels of 500 lines would be 125 million
      @additionals_field_list_lines = 0 if stack.empty?
      raise l(:error_circular_inclusion) if page && stack.include?(page.id)

      if stack.size >= Additionals::FieldList::MAX_NESTING
        raise Additionals::FieldList::Error.new(:error_field_list_nested_too_deep, depth: Additionals::FieldList::MAX_NESTING)
      end

      stack.push page&.id
      begin
        yield
      ensure
        stack.pop
      end
    end

    def query_source_description(query)
      return unless query.description?

      tag.div textilizable(query, :description), class: 'wiki'
    end

    def entity_avatar_attachment?(entity, attachment)
      entity.respond_to?(:avatar_attachment?) && entity.avatar_attachment?(attachment)
    end

    def render_recently_updated_wiki_page_group(pages)
      tag.ul class: 'wiki-flat' do
        safe_join(
          pages.map do |page|
            tag.li link_to(page.pretty_title, project_wiki_page_path(page.project, page.title))
          end
        )
      end
    end
  end
end
