# frozen_string_literal: true

module Additionals
  # The names of the settings of Redmine on a tab of its settings, for the
  # search of the extended settings. Redmine has no list of them: they are read
  # from the source of the partial of the tab, a field of a setting helper of
  # Redmine (setting_select :login_required, label: ...), a label of Redmine
  # (setting_label :favicon) or a label right before a field without one of
  # its own (default query), or a legend naming a setting
  # (l(:setting_issue_list_default_columns)). A field with a name built at
  # runtime or without one is left out.
  module RedmineSettingNames
    FIELD = /setting_(?:select|multiselect|text_field|textarea|check_box|password_field|label)\s*\(?\s*:(\w+)(.*?)%>/m
    LABEL_BEFORE = %r{<label>\s*<%=\s*l\(\s*:(\w+)\s*\)\s*%>\s*</label>\s*<%=\s*setting_\w+\s*\(?\s*:(\w+)}
    # A symbol or a text as is, false or a name built at runtime as nil
    LABEL = /(?::label\s*=>|\blabel:)\s*(?::(\w+)|'([^'#]*)'|"([^"#]*)"|\S)/
    NAMED = /\bl\(\s*:setting_(\w+)\s*\)/

    class << self
      # The settings on the tab of the partial with their name in the language
      # of the user, each name once
      def search_entries(partial)
        entries = names(partial).map { |key, label| { key:, label: label.is_a?(Symbol) ? ::I18n.t(label) : label } }
        entries.uniq! { |entry| entry[:label] }
        entries
      end

      # The settings on the tab of the partial with the locale key of their
      # name (or a text), read once per process
      def names(partial)
        (@names ||= {})[partial.to_s] ||= read(source(partial)).freeze
      end

      private

      def source(partial)
        ActionView::LookupContext.new(ActionController::Base.view_paths).find_template(partial.to_s, [], true).source
      rescue ActionView::MissingTemplate
        ''
      end

      def read(source)
        names = source.scan(FIELD).each_with_object({}) do |(key, options), found|
          label = field_label key, options
          found[key.to_sym] ||= label if label
        end
        source.scan(LABEL_BEFORE).each { |label, key| names[key.to_sym] ||= label.to_sym }
        source.scan(NAMED).flatten.each { |key| names[key.to_sym] ||= :"setting_#{key}" if setting? key }
        names.select { |key, _label| setting? key }
      end

      # The name of the field as Redmine labels it, nil without one to read
      def field_label(key, options)
        match = LABEL.match options
        return (:"setting_#{key}" if ::I18n.exists? "setting_#{key}") unless match

        symbol, single, double = match.captures
        symbol&.to_sym || single || double
      end

      def setting?(key)
        Setting.available_settings.key? key.to_s
      end
    end
  end
end
