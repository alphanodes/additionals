# frozen_string_literal: true

module SettingsTiles
  # A tile of the extended settings: what a plugin showed as a tab of its
  # settings. A subclass in lib/settings_tiles/ of its plugin declares it:
  #
  #   class IssueReminderTile < Base
  #     key :reminders
  #     label :label_issue_reminders
  #     topic :issues
  #     icon 'bell'
  #
  #     setting :reminder_days, type: :integer, required: true, default: 3
  #   end
  #
  # Its partial is my_plugin/settings/_reminders.html.slim (see partial).
  #
  # The plugin of a tile is the one whose directory holds its file: its
  # settings are stored for that plugin. Settings use the format of
  # Additionals::SettingsSchema. A tile with settings shows its partial in a
  # form, one without (e.g. a list of objects) only its partial, one with url
  # leads to that page. What depends on the data is a class method
  # (available?, in_use?, after_save), the rest is declared and inherited.
  #
  # Tile classes are loaded at boot, also by db:create and db:migrate: the
  # class body may not read the database, a lambda of a setting may.
  class Base
    extend RedminePluginKit::Extensions::Abstract

    class_attribute :key_value, :label_value, :label_with_plugin_name, :topic_value, :topic_label_value,
                    :icon_value, :icon_plugin_value, :partial_value, :url_value, :plugin_value,
                    :redmine_settings_value, instance_writer: false
    class_attribute :search_terms_value, instance_writer: false, default: [].freeze
    class_attribute :settings_definitions, instance_writer: false, default: {}.freeze

    class << self
      # The tile in its address, unique within its plugin
      def key(*value)
        value.empty? ? key_value : self.key_value = value.first.to_sym
      end

      # A locale key or a name that needs no translation (e.g. of a service).
      # with_plugin_name: the locale key gets the name the plugin is registered
      # with as name, e.g. "Help for Passwords".
      def label(*value, with_plugin_name: false)
        return label_value if value.empty?

        self.label_value = value.first
        self.label_with_plugin_name = with_plugin_name
      end

      def label_text
        return I18n.t label_value, name: plugin_name if label_with_plugin_name

        label_value.is_a?(Symbol) ? I18n.t(label_value) : label_value.to_s
      end

      # A topic of SettingsTiles::TOPICS, or a topic of the plugin with the
      # locale key of its label (e.g. topic :db, label: :project_module_db)
      def topic(*value, label: nil)
        return topic_value if value.empty?

        self.topic_value = value.first.to_sym
        self.topic_label_value = label
      end

      # Icon of the sprite of Redmine, of a plugin with plugin:
      def icon(*value, plugin: nil)
        return icon_value if value.empty?

        self.icon_value = value.first
        self.icon_plugin_value = plugin
      end

      def icon_plugin
        icon_plugin_value
      end

      # The partial of the tile: by convention <plugin>/settings/<key>, the
      # plugin without its prefix redmine_ (my_plugin/settings/reminders); none for
      # a tile with url. Declared only where it differs.
      def partial(*value)
        return self.partial_value = value.first unless value.empty?
        return partial_value if partial_value

        "#{plugin.delete_prefix 'redmine_'}/settings/#{key}" if url.nil?
      end

      # A page of its own the tile leads to, as path or route hash
      def url(*value)
        value.empty? ? url_value : self.url_value = value.first
      end

      # The tab of the settings of Redmine the tile complements, by its name
      # (e.g. projects): pages of both lead to each other, see
      # SettingsTiles.related
      def redmine_settings(*value)
        value.empty? ? redmine_settings_value : self.redmine_settings_value = value.first.to_sym
      end

      # What the search finds the tile by besides its label, its settings, its
      # topic and the name of its plugin: locale keys, or names that need no
      # translation, e.g. search_terms :label_roadmap, 'Kanban'. Added to those
      # of the superclass.
      def search_terms(*terms)
        terms.empty? ? search_terms_value : self.search_terms_value = (search_terms_value + terms).freeze
      end

      def setting(name, **definition)
        self.settings_definitions = settings_definitions.merge(name.to_sym => definition).freeze
      end

      def settings
        settings_definitions
      end

      # The default columns and totals of a list as the partial
      # additionals/settings_list_defaults shows them, e.g. list_defaults
      # :entry, columns: %w[name updated_on]; totals: false for a list
      # without
      def list_defaults(type, columns:, totals: true)
        setting :"#{type}_list_defaults", type: :hash, label: :additionals_query_list_defaults,
                                          default: { column_names: columns }
        list_default_totals type if totals
      end

      # The default totals of a list (partial additionals/settings_list_totals)
      def list_default_totals(type)
        setting :"#{type}_list_default_totals", type: :list, label: :additionals_query_list_default_totals
      end

      # The settings with the name their form shows: the declared label (a
      # locale key or a text), by convention the locale key label_<setting>
      def labeled_settings
        settings.to_h { |key, definition| [key, definition.merge(label: declared_label(key, definition))] }
      end

      # The name of a setting as its form shows it, nil without one
      def setting_label(key)
        definition = settings[key.to_sym]
        label = declared_label key, definition if definition
        label.is_a?(Symbol) ? I18n.t(label) : label&.to_s
      end

      # The names of the settings to find them by, each once; a setting that
      # does not exist in the context (if:) is not on the form
      def search_entries
        keys = Additionals::SettingsSchema.new(settings).available_keys
        entries = keys.filter_map { |key| (label = setting_label key) && { key:, label: } }
        entries.uniq! { |entry| entry[:label] }
        entries
      end

      # The plugin whose lib/settings_tiles/ holds the class; a test names it
      def plugin(*value)
        return self.plugin_value = value.first.to_s unless value.empty?

        plugin_value || (@plugin_of_source ||= plugin_of_source)
      end

      # The name the plugin is registered with, e.g. "Passwords"
      def plugin_name
        Redmine::Plugin.find(plugin).name.to_s
      rescue Redmine::PluginNotFound
        plugin
      end

      # Unique over all plugins: a subclass with the same one takes the place
      # of its superclass, see RedminePluginKit::Extensions.classes
      def tile_id
        "#{plugin}/#{key}"
      end

      def form?
        settings.any?
      end

      # Whether the tile shows right now, e.g. a quick start while it is active
      def available?
        true
      end

      # For a tile that also manages records: whether there are some
      def in_use?
        false
      end

      # Called with the changes of a save ({ key => [old, new] }), returns a
      # warning to show or nil, e.g. to rebuild data after a changed setting
      def after_save(_changes)
        nil
      end

      # No setting of the tile has a value of its own: only changes are
      # stored, a reset one as nil. A tile without settings has no defaults,
      # one that also manages records is set up as soon as there are some.
      def on_defaults?
        values = AdditionalsSetting.values plugin
        form? && settings.keys.all? { |key| values[key].nil? } && !in_use?
      end

      def list_keys
        keys_of_type :list
      end

      def hash_keys
        keys_of_type :hash
      end

      private

      def declared_label(key, definition)
        definition.fetch(:label) { :"label_#{key}" if I18n.exists? "label_#{key}" }
      end

      def keys_of_type(type)
        settings.select { |_key, definition| definition[:type] == type }.keys
      end

      def plugin_of_source
        path = Object.const_source_location(name)&.first if name
        dir = Redmine::PluginLoader.directories.map(&:to_s).find { |plugin_dir| path&.start_with? "#{plugin_dir}/" }
        raise ArgumentError, "#{self}: its plugin is unknown, declare it with plugin" unless dir

        File.basename dir
      end
    end

    abstract!
  end
end
