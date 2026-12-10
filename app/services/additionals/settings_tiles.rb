# frozen_string_literal: true

module Additionals
  # Tiles of the page of extended settings: what a plugin showed as a tab of its
  # settings, registered by the plugin in its setup:
  #
  #   Additionals::SettingsTiles.register 'redmine_x', :general,
  #                                       label: :label_general, topic: :issues,
  #                                       icon: 'list-details', icon_plugin: 'additionals',
  #                                       partial: 'x/settings/general',
  #                                       settings: { closing: { type: :boolean } }
  #
  # The settings are declared as for Additionals::SettingsSchema. A tile with
  # settings shows its partial in a form, one without (e.g. a list of objects)
  # only its partial. The setup of a plugin runs again after a reload of the
  # code, so registering the same tile again replaces it.
  module SettingsTiles
    # The topics several plugins share, in their order, with the locale key of
    # their label. A setting belongs to the topic it acts on, not to the plugin
    # it comes from; the topics follow the tabs of the settings of Redmine where
    # they fit. A topic of a single plugin is registered by it (register_topic).
    TOPICS = { general: :label_general,
               menus: :label_settings_topic_menus,
               texts_editor: :label_settings_topic_texts_editor,
               integrations: :label_integrations,
               projects: :label_project_plural,
               users: :label_user_plural,
               issues: :label_issue_plural,
               working_time: :label_settings_topic_working_time,
               wiki: :label_wiki,
               lists: :label_settings_topic_lists,
               privacy: :label_settings_topic_privacy,
               help: :label_settings_topic_help }.freeze

    Tile = Data.define :plugin, :key, :label, :topic, :icon, :icon_plugin, :partial, :settings, :condition do
      def form?
        settings.any?
      end

      # A tile with a condition (if:) shows only while it is met
      def available?
        condition.nil? || condition.call ? true : false
      end

      def list_keys
        settings.select { |_key, definition| definition[:type] == :list }.keys
      end
    end

    @tiles = {}
    @plugin_topics = {}

    class << self
      # A topic only one plugin has, with its label from that plugin, placed
      # after a topic of TOPICS
      def register_topic(key, label:, after:)
        raise ArgumentError, "unknown topic #{after.inspect} to place #{key} after" unless TOPICS.key? after

        @plugin_topics[key.to_sym] = { label:, after: }
      end

      # All topics in their order, with the locale key of their label
      def topics
        TOPICS.each_with_object({}) do |(key, label), topics|
          topics[key] = label
          @plugin_topics.each { |plugin_key, topic| topics[plugin_key] = topic[:label] if topic[:after] == key }
        end
      end

      # icon of the sprite of Redmine, of a plugin with icon_plugin; if: a
      # lambda, the tile shows only while it returns true
      def register(plugin, key, label:, topic:, partial:, icon: nil, icon_plugin: nil, settings: {}, if: nil)
        raise ArgumentError, "unknown topic #{topic.inspect} of tile #{key}" unless topics.key? topic

        tile = Tile.new(plugin: plugin.to_s, key: key.to_sym, label:, topic:, icon:, icon_plugin:, partial:,
                        settings: settings.transform_keys(&:to_sym).freeze, condition: binding.local_variable_get(:if))
        @tiles[[tile.plugin, tile.key]] = tile
        @definitions = nil
        AdditionalsSetting.clear_cache
      end

      def unregister_topic(key)
        @plugin_topics.delete key.to_sym
      end

      def unregister(plugin, key)
        @tiles.delete [plugin.to_s, key.to_sym]
        @definitions = nil
        AdditionalsSetting.clear_cache
      end

      # A tile that shows, nil for one unknown or not available
      def find(plugin, key)
        tile = @tiles[[plugin.to_s, key.to_s.to_sym]]
        tile if tile&.available?
      end

      # The tiles that show, ordered by topic, then by label
      def all
        order = topics.keys
        @tiles.values.select(&:available?).sort_by { |tile| [order.index(tile.topic), label(tile).downcase] }
      end

      # All tiles of a plugin, also those not available right now
      def of_plugin(plugin)
        @tiles.values.select { |tile| tile.plugin == plugin.to_s }
      end

      # The settings of all tiles of a plugin
      # The settings of all tiles of a plugin, kept until a tile changes: read
      # with every setting of the plugin
      def definitions(plugin)
        (@definitions ||= {})[plugin.to_s] ||= of_plugin(plugin).reduce({}) { |all, tile| all.merge tile.settings }.freeze
      end

      # label: a locale key, or a name that needs no translation (e.g. of a service)
      def label(tile)
        tile.label.is_a?(Symbol) ? ::I18n.t(tile.label) : tile.label.to_s
      end

      def topic_label(topic)
        ::I18n.t topics.fetch(topic)
      end
    end
  end
end
