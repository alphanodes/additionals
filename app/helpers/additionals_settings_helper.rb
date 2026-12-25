# frozen_string_literal: true

module AdditionalsSettingsHelper
  # The configuration of a plugin in the list of plugins: one with extended
  # settings leads to its tiles, any other to its settings of Redmine
  def plugin_settings_path(plugin, *)
    return extended_settings_path plugin: plugin.to_param if Additionals::ExtendedSettings.used_by? plugin.to_param

    super
  end

  # A tile of the page of extended settings: its icon and label, and a small
  # icon with the name of the plugin that provides it as tooltip (none for a
  # tab of Redmine). related: smaller, below a page of settings, without the
  # grey of a tile on its defaults and without the texts for a search.
  # search_only: hidden until the search finds it.
  def extended_settings_tile(tile, related: false, search_only: false)
    content = safe_join [tag.span(sprite_icon(tile.icon || 'settings', plugin: tile.icon_plugin), class: 'additionals-tile-icon'),
                         tag.span(SettingsTiles.label(tile), class: 'additionals-tile-label',
                                                             data: { additionals_tiles_search_target: 'label' }),
                         extended_settings_tile_plugin(tile)].compact
    link_to content, tile.url || extended_setting_path(tile.plugin, tile.key),
            class: ['additionals-tile',
                    ('additionals-tile-related' if related),
                    ('additionals-tile-default' if !related && tile.on_defaults?)],
            hidden: search_only,
            data: (additionals_settings_tile_search_data(tile, search_only:) unless related)
  end

  # The styles of the tiles in the head of the page and, with anchor, the
  # script that leads to the field of a setting (#setting-<name>), each once
  # however many parts of the page ask for them
  def extended_settings_assets(anchor: false)
    @extended_settings_assets ||= Set.new
    content_for :header_tags, stylesheet_link_tag('additionals-tiles', plugin: 'additionals') if @extended_settings_assets.add? :css
    return unless anchor && @extended_settings_assets.add?(:anchor)

    javascript_include_tag 'controllers/additionals_setting_anchor_controller', plugin: 'additionals', type: 'module'
  end

  # The fields of a tile form. A multiple select left empty sends nothing: a
  # list is sent empty first, the chosen values follow. A structure whose
  # fields were all removed (e.g. rows of a table) is sent with a mark only.
  # Both only for fields the partial renders: one it leaves out (e.g. shown
  # on a condition) is not sent and keeps its value.
  def extended_settings_fields(tile, fields)
    marks = tile.list_keys.filter_map do |key|
      hidden_field_tag "settings[#{key}][]", '', id: nil if fields.include? "settings[#{key}][]"
    end
    tile.hash_keys.each do |key|
      next unless fields.include? "settings[#{key}]["

      marks << hidden_field_tag("settings[#{key}][#{Additionals::SettingsSchema::FORM_HASH_MARK}]", '', id: nil)
    end
    safe_join [*marks, tag.div(fields, class: 'box tabular settings additionals-tile-fields')]
  end

  # The topics for the filter in the order of the page, all of them first
  def extended_settings_topic_options(topics, selected)
    options = topics.map { |topic| [SettingsTiles.topic_label(topic), topic] }
    options_for_select [[l(:label_all), '']] + options, selected
  end

  # The plugins with tiles by name for the filter, all of them first
  def extended_settings_plugin_options(plugins, selected)
    options = plugins.map { |plugin| [extended_settings_plugin_name(plugin), plugin] }
                     .sort_by! { |name, _plugin| name.downcase }
    options_for_select [[l(:label_all), '']] + options, selected
  end

  # The plugin of a tile, leading to the overview with its tiles only
  def extended_settings_plugin_link(plugin)
    link_to sprite_icon('plugins', l(:label_settings_tile_plugin, plugin: extended_settings_plugin_name(plugin))),
            extended_settings_path(plugin:),
            class: 'icon additionals-tile-plugin-link'
  end

  # The heading of the overview filtered by topic or plugin, nil without filter
  def extended_settings_filter_title
    topic = SettingsTiles.topic_label @topic if @topic
    plugin = extended_settings_plugin_name @plugin if @plugin
    topic && plugin ? "#{topic} (#{plugin})" : topic || plugin
  end

  def extended_settings_plugin_name(plugin)
    Redmine::Plugin.registered_plugins[plugin.to_sym]&.name || plugin
  end

  def additionals_settings_checkbox(name, **options)
    active_value = options.delete(:active_value).presence || @settings.present? && @settings[name]
    tag_name = options.delete(:tag_name).presence || "settings[#{name}]"

    value = options.delete :value
    value_is_bool = options.delete :value_is_bool
    custom_value = if value.nil?
                     value = 1
                     false
                   else
                     value = 1 if value_is_bool
                     true
                   end

    checked = if custom_value && !value_is_bool
                active_value
              else
                RedminePluginKit.true? active_value
              end

    s = [label_tag(tag_name, additionals_settings_label(name, options))]
    s << hidden_field_tag(tag_name, 0, id: nil) if !custom_value || value_is_bool
    s << check_box_tag(tag_name, value, checked, **options)
    safe_join s
  end

  def additionals_settings_numberfield(name, **)
    additionals_settings_input_field(:number_field_tag, name, **)
  end

  def additionals_settings_textfield(name, **)
    additionals_settings_input_field(:text_field_tag, name, **)
  end

  # A key of another system, not the login of the user: browsers must not fill a saved
  # login into it. Firefox counts such a filled field as a change and offers to update the
  # login on the next page change, e.g. when switching settings tabs.
  def additionals_settings_passwordfield(name, autocomplete: 'new-password', **)
    additionals_settings_input_field(:password_field_tag, name, autocomplete:, **)
  end

  def additionals_settings_urlfield(name, **)
    additionals_settings_input_field(:url_field_tag, name, **)
  end

  def additionals_settings_timefield(name, **)
    additionals_settings_input_field(:time_field_tag, name, **)
  end

  # The date picker of the browser, stored as it sends the day (2022-06-04)
  def additionals_settings_datefield(name, **)
    additionals_settings_input_field(:date_field_tag, name, **)
  end

  def additionals_settings_select(name, values, **options)
    tag_name = options.delete(:tag_name).presence || "settings[#{name}]"
    safe_join [label_tag(tag_name, additionals_settings_label(name, options)),
               select_tag(tag_name, values, **options)]
  end

  def additionals_settings_colorscheme_select(name, **options)
    tag_name = options.delete(:tag_name).presence || "settings[#{name}]"
    safe_join [label_tag(tag_name, additionals_settings_label(name, options)),
               chartjs_colorscheme_select_tag(tag_name, @settings[name], **options)]
  end

  def additionals_settings_textarea(name, **options)
    tag_name = options.delete(:tag_name).presence || "settings[#{name}]"
    value = if options.key? :value
              options.delete :value
            elsif @settings.present?
              @settings[name]
            end

    with_toolbar = options.delete :wiki_toolbar
    options[:class] = 'wiki-edit' unless options.key? :class
    options[:rows] = addtionals_textarea_cols value unless options.key? :rows

    label = label_tag tag_name, additionals_settings_label(name, options)
    # With wiki_toolbar: the textarea with the toolbar of the text formatting
    safe_join [label, with_toolbar ? wiki_textarea_tag(tag_name, value, options) : text_area_tag(tag_name, value, **options)]
  end

  # NOTE: overwrite redmine to use showSettingsTab instead of showTab to support tabs for plugins
  def get_tab_action(tab)
    return super if action_name != 'plugin'

    if tab[:onclick]
      tab[:onclick]
    elsif tab[:partial]
      "showPluginSettingsTab('#{tab[:name]}', this.href)"
    end
  end

  def values_for_sort_columns(klass)
    klass.new
         .available_sortable_columns
         .collect { |column| [column.caption, column.name.to_s] }
  end

  private

  def extended_settings_tile_plugin(tile)
    return unless tile.plugin

    tag.span sprite_icon('plugins'), class: 'additionals-tile-plugin',
                                     title: l(:label_settings_tile_plugin, plugin: extended_settings_plugin_name(tile.plugin))
  end

  # The name of a setting on the page of its tile as the tile declares it,
  # elsewhere by convention
  def extended_settings_label(name)
    @tile&.setting_label(name) || l("label_#{name}")
  end

  def additionals_settings_label(name, options)
    label = options.delete :label
    label_title = if label.present?
                    [label.is_a?(Symbol) ? l(label) : label]
                  else
                    [extended_settings_label(name)]
                  end

    label_title << tag.span('*', class: 'required') if options[:required].present?
    safe_join label_title, ' '
  end

  def additionals_settings_input_field(tag_field, name, **options)
    tag_name = options.delete(:tag_name).presence || "settings[#{name}]"
    default_setting = options.delete :default_setting

    value = if options.key? :value
              options.delete :value
            elsif @settings.present? && @settings.key?(name)
              @settings[name]
            elsif default_setting
              default_setting
            end

    safe_join [label_tag(tag_name, additionals_settings_label(name, options)),
               send(tag_field, tag_name, value, **options)], ' '
  end
end
