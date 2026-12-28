# frozen_string_literal: true

module AdditionalsQueriesHelper
  def additionals_limit_for_pager
    params[:search].present? ? Additionals.max_live_search_results : per_page_option
  end

  def render_live_search_info(entries:, count: nil)
    return if count.nil? ||
              count <= Additionals.max_live_search_results ||
              entries.count < Additionals.max_live_search_results

    tag.p class: 'icon icon-warning' do
      tag.em class: 'info' do
        l :info_live_search_result_restriction, value: Additionals.max_live_search_results
      end
    end
  end

  # me_value is the id the "<< me >>" entry carries. The default 'me' is the query filter
  # contract (Query resolves it per user at runtime). Form fields writing to an *_id column
  # MUST pass me_value: User.current.id instead - a literal 'me' casts to integer 0 there and
  # produces an invalid foreign key (see Redmine core's principals_options_for_select).
  def render_grouped_users_for_select_field(users, search_term: nil, with_me: true, with_ano: false, me_value: 'me',
                                            involved_principals: nil, use_assignment_frequency: false,
                                            apply_assignee_format: false)
    @users = { active: [], groups: [], registered: [], locked: [] }
    # Involved principals outside the scope cannot be assigned, like in core they are shown disabled
    assignable_ids = involved_principals.present? ? users.where(id: involved_principals.map(&:id)).ids : []
    @involved_principals = involved_principals&.map do |p|
      { id: p.id, name: p.name, obj: p, disabled: assignable_ids.exclude?(p.id) }
    end || []

    sorted_users = if search_term.present?
                     users.like(search_term)
                          .limit(AdditionalsConf.autocomplete_entries)
                          .to_a
                          .sort_by(&:name)
                   elsif use_assignment_frequency
                     select_by_assignment_frequency users
                   else
                     select_recent_users_and_groups users
                   end

    sorted_users.each do |user|
      case user.type
      when 'User'
        case user.status
        when Principal::STATUS_ACTIVE
          @users[:active] << { id: user.id, name: user.name, obj: user }
        when Principal::STATUS_REGISTERED
          @users[:registered] << { id: user.id, name: user.name, obj: user }
        when Principal::STATUS_LOCKED
          @users[:locked] << { id: user.id, name: user.name, obj: user }
        end
      when 'Group'
        @users[:groups] << { id: user.id, name: user.name, obj: user }
      end
    end

    # Additionals.debug "with_me: #{with_me}"
    # Additionals.debug "active: #{@users[:active].pluck :id}"
    # Additionals.debug "locked: #{@users[:locked].pluck :id}"
    # Additionals.debug "groups: #{@users[:groups].pluck :id}"

    # Ordered [label, user_hashes] optgroup sections rendered by the partial.
    # For assignee contexts the order/grouping follows Setting.assignee_dropdown_display_format.
    @grouped_user_sections = grouped_user_sections apply_assignee_format: apply_assignee_format

    respond_to do |format|
      format.html { head :not_acceptable }
      format.json do
        render layout: false,
               partial: 'auto_completes/grouped_users',
               locals: { with_me: with_me && offer_me_entry?(users, me_value) &&
                                  (search_term.blank? || l(:label_me).downcase.include?(search_term.downcase)),
                         with_ano: with_ano && (search_term.blank? || l(:label_user_anonymous).downcase.include?(search_term.downcase)),
                         me_value:,
                         sep_required: false }
      end
    end
  end

  def additionals_query_to_xlsx(query, no_id_link: false, entries: query.entries)
    require 'write_xlsx'

    options = { no_id_link:,
                filename: StringIO.new(+'') }

    export_to_xlsx entries, query.columns, options
    options[:filename].string
  end

  def additionals_result_to_xlsx(items, columns, options)
    raise 'option filename is mission' if options[:filename].blank?

    require 'write_xlsx'
    export_to_xlsx items, columns, options
  end

  def export_to_xlsx(items, columns, options)
    workbook = WriteXLSX.new options[:filename]
    worksheet = workbook.add_worksheet

    # Freeze header row and # column.
    freeze_row = options[:freeze_first_row].nil? || options[:freeze_first_row] ? 1 : 0
    freeze_column = options[:freeze_first_column].nil? || options[:freeze_first_column] ? 1 : 0
    worksheet.freeze_panes freeze_row, freeze_column

    options[:columns_width] = if options[:xlsx_write_header_row].present?
                                send options[:xlsx_write_header_row], workbook, worksheet, columns
                              else
                                xlsx_write_header_row workbook, worksheet, columns
                              end
    options[:columns_width] = if options[:xlsx_write_item_rows].present?
                                send options[:xlsx_write_item_rows], workbook, worksheet, columns, items, options
                              else
                                xlsx_write_item_rows workbook, worksheet, columns, items, options
                              end
    columns.size.times do |index|
      worksheet.set_column index, index, options[:columns_width][index]
    end

    workbook.close
  end

  def xlsx_write_header_row(workbook, worksheet, columns)
    columns_width = []
    columns.each_with_index do |c, index|
      value = if c.is_a? String
                c
              else
                c.caption.to_s
              end

      worksheet.write 0, index, value, workbook.add_format(xlsx_cell_format(:header))
      columns_width << xlsx_get_column_width(value)
    end
    columns_width
  end

  def xlsx_write_item_rows(workbook, worksheet, columns, items, options)
    hyperlink_format = workbook.add_format xlsx_cell_format(:link)
    even_text_format = workbook.add_format xlsx_cell_format(:text, '', 0)
    even_text_format.set_num_format 0x31
    odd_text_format = workbook.add_format xlsx_cell_format(:text, '', 1)
    odd_text_format.set_num_format 0x31

    items.each_with_index do |line, line_index|
      columns.each_with_index do |c, column_index|
        value = csv_content(c, line).dup
        if c.name == :id # ID
          if options[:no_id_link]
            # id without link
            worksheet.write(line_index + 1,
                            column_index,
                            value,
                            workbook.add_format(xlsx_cell_format(:cell, value, line_index)))
          else
            link = send :"#{line.class.name.underscore}_url", id: line.id
            worksheet.write line_index + 1, column_index, link, hyperlink_format, value
          end
        elsif xlsx_hyperlink_cell? value
          worksheet.write line_index + 1, column_index, value[0..254], hyperlink_format, value
        elsif !c.inline?
          # block column can be multiline strings
          value.gsub! "\r\n", "\n"
          text_format = line_index.even? ? even_text_format : odd_text_format
          worksheet.write_rich_string line_index + 1, column_index, value, text_format
        else
          worksheet.write(line_index + 1,
                          column_index,
                          value,
                          workbook.add_format(xlsx_cell_format(:cell, value, line_index)))
        end

        width = xlsx_get_column_width value
        options[:columns_width][column_index] = width if options[:columns_width][column_index] < width
      end
    end
    options[:columns_width]
  end

  def xlsx_get_column_width(value)
    value_str = value.to_s

    # 1.1: margin
    width = (value_str.length + value_str.chars.count { |e| !e.ascii_only? }) * 1.1 + 1
    # 30: max width
    [width, 30].min
  end

  def xlsx_cell_format(type, value = 0, index = 0)
    format = { border: 1, text_wrap: 1, valign: 'top' }
    case type
    when :header
      format[:bold] = 1
      format[:color] = 'white'
      format[:bg_color] = 'gray'
    when :link
      format[:color] = 'blue'
      format[:underline] = 1
      format[:bg_color] = 'silver' unless index.even?
    else
      format[:bg_color] = 'silver' unless index.even?
      format[:color] = 'red' if value.is_a?(Numeric) && value.negative?
    end

    format
  end

  def xlsx_hyperlink_cell?(token)
    return false if token.blank? || !token.is_a?(String)

    # Match http, https or ftp URL
    %r{\A[fh]tt?ps?://}.match?(token) ||
      # Match mailto:
      token.start_with?('mailto:') ||
      # Match internal or external sheet link
      /\A(?:in|ex)ternal:/.match?(token)
  end

  # Takes the unsaved entries themselves, not their ids: that is what lets the
  # message say WHY they failed. Core dropped its own bulk save flash with
  # r13943 and re-renders the bulk edit form instead, which needs such a form
  # to exist. Where a bulk update runs without one, the reasons go into the
  # flash, grouped by bulk_edit_error_messages just as core lists them.
  def set_flash_from_bulk_save(entries, unsaved, name_plural:)
    if unsaved.empty?
      flash[:notice] = flash_msg :update unless entries.empty?
      return
    end

    view = ApplicationController.helpers
    summary = l :notice_failed_to_save_entries,
                name_plural:,
                count: unsaved.size,
                total: entries.size,
                ids: "##{unsaved.map(&:id).join ', #'}"
    reasons = view.bulk_edit_error_messages(unsaved).map { |message| view.content_tag :li, message }

    flash[:error] = view.safe_join [summary, view.content_tag(:ul, view.safe_join(reasons))]
  end

  # Returns the query definition as hidden field tags
  # columns in ignored_column_names are skipped (names as symbols)
  # TODO: this is a temporary fix and should be removed
  # after https://www.redmine.org/issues/29830 is in Redmine core.
  def query_as_hidden_field_tags(query, with_block_columns: false)
    tags = hidden_field_tag 'set_filter', '1', id: nil

    if query.filters.present?
      query.filters.each do |field, filter|
        tags << hidden_field_tag('f[]', field, id: nil)
        tags << hidden_field_tag("op[#{field}]", filter[:operator], id: nil)
        filter[:values].each do |value|
          tags << hidden_field_tag("v[#{field}][]", value, id: nil)
        end
      end
    else
      tags << hidden_field_tag('f[]', '', id: nil)
    end

    ignored_block_columns = with_block_columns ? [] : query.block_columns.map(&:name)
    query.columns.each do |column|
      next if ignored_block_columns.include? column.name

      tags << hidden_field_tag('c[]', column.name, id: nil)
    end
    if query.totalable_names.present?
      query.totalable_names.each do |name|
        tags << hidden_field_tag('t[]', name, id: nil)
      end
    end
    tags << hidden_field_tag('group_by', query.group_by, id: nil) if query.group_by.present?
    tags << hidden_field_tag('sort', query.sort_criteria.to_param, id: nil) if query.sort_criteria.present?

    tags
  end

  def build_search_query_term(params)
    (params[:q] || params[:term]).to_s.strip
  end

  def link_to_nonzero(value, path)
    value.zero? ? value : link_to(value, path)
  end

  def link_to_issues(issues)
    safe_join(issues.map { |issue| link_to_issue(issue, subject: false, tracker: false) }, ', ')
  end

  private

  # Builds the ordered list of [label, user_hashes] optgroup sections for the
  # grouped users of select fields. Without assignee format the legacy order
  # (active, groups, registered, locked) is preserved. In an assignee context
  # the order/grouping follows Setting.assignee_dropdown_display_format.
  # "<< me >>" of a form field (+me_value+ is an id) stands for the user, who
  # may only be chosen where the list holds the user, as core does it; in a
  # query filter ('me') it stands for whoever looks at the query
  def offer_me_entry?(users, me_value)
    me_value.to_s == 'me' || users.exists?(id: User.current.id)
  end

  def grouped_user_sections(apply_assignee_format:)
    groups_section = [l(:label_group_plural), @users[:groups]] if @users[:groups].present?

    return legacy_grouped_user_sections unless apply_assignee_format && groups_section

    users_sections = user_status_sections

    case Setting.assignee_dropdown_display_format.to_s
    when 'groups_then_users'
      [groups_section, *users_sections]
    when 'users_by_group'
      grouped_user_sections_by_group
    else # users_then_groups (default)
      [*users_sections, groups_section]
    end
  end

  # Legacy order kept identical to the previous partial output.
  def legacy_grouped_user_sections
    %i[active groups registered locked].filter_map do |key|
      next if @users[key].blank?

      label = key == :groups ? l(:label_group_plural) : l("status_#{key}")
      [label, @users[key]]
    end
  end

  def user_status_sections
    %i[active registered locked].filter_map do |status|
      [l("status_#{status}"), @users[status]] if @users[status].present?
    end
  end

  # Groups first (so a group itself stays selectable), then each group's members,
  # then remaining ungrouped users - mirrors Redmine core's
  # principal_users_by_group_optgroups_for_select.
  def grouped_user_sections_by_group
    all_users = @users[:active] + @users[:registered] + @users[:locked]
    member_ids_by_group = user_ids_by_group @users[:groups].pluck(:id), all_users.pluck(:id)

    sections = [[l(:label_group_plural), @users[:groups]]]

    grouped_ids = []
    @users[:groups].each do |group|
      member_ids = member_ids_by_group[group[:id]] || []
      members = all_users.select { |u| member_ids.include? u[:id] }
      next if members.blank?

      grouped_ids.concat member_ids
      sections << [group[:name], members]
    end

    ungrouped = all_users.reject { |u| grouped_ids.include? u[:id] }
    sections << [l(:label_user_plural), ungrouped] if ungrouped.present?
    sections
  end

  # Single query mapping group_id => [user_id, ...] to avoid N+1 over groups.
  def user_ids_by_group(group_ids, user_ids)
    return {} if group_ids.blank? || user_ids.blank?

    User.where(id: user_ids)
        .joins(:groups)
        .where(groups: { id: group_ids })
        .pluck(Arel.sql('groups_users.group_id'), :id)
        .group_by(&:first)
        .transform_values { |rows| rows.map(&:last) }
  end

  # Users ordered by their last login and groups by name, each up to the limit.
  # Groups never log in, ordered together with the users they would never make the list.
  def select_recent_users_and_groups(scope)
    limit = AdditionalsConf.autocomplete_entries
    principals = scope.select("users.*, #{User.table_name}.last_login_on IS NULL AS select_order")
                      .where(type: 'User')
                      .order("select_order ASC, #{User.table_name}.last_login_on DESC")
                      .limit(limit)
                      .to_a
    principals.concat scope.where(type: 'Group').sorted.limit(limit).to_a unless scope.klass <= User
    principals.sort_by(&:name)
  end

  def select_by_assignment_frequency(scope)
    limit = AdditionalsConf.autocomplete_entries

    # Subquery: principal IDs ranked by issue assignment count
    frequency_ids = Issue.where(assigned_to_id: scope.select(:id))
                         .group(:assigned_to_id)
                         .order('COUNT(assigned_to_id) DESC')
                         .limit(limit)
                         .pluck(:assigned_to_id)

    # Fill remaining slots with principals that have no assignments
    if frequency_ids.length < limit
      remaining = limit - frequency_ids.length
      filler_ids = Principal.where(id: scope.where.not(id: frequency_ids).select(:id))
                            .order(:lastname, :firstname)
                            .limit(remaining)
                            .pluck(:id)
      frequency_ids.concat filler_ids
    end

    scope.where(id: frequency_ids)
         .to_a
         .sort_by(&:name)
  end
end
