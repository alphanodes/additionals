# frozen_string_literal: true

# Tiles of the page of extended settings as classes, a file each in
# lib/settings_tiles/ of its plugin, see SettingsTiles::Base and
# RedminePluginKit::Extensions. A plugin with settings of Redmine instead of
# extended ones (e.g. of another vendor) gets a tile to its settings page.
module SettingsTiles
  # The topics several plugins share with the locale key of their label,
  # shown in the alphabet of the language of the user. A setting belongs to
  # the topic it acts on, not to the plugin it comes from. A topic of a single
  # plugin is declared by its tiles (topic :db, label: :project_module_db).
  # other_plugins holds the plugins with settings of Redmine.
  TOPICS = { general: :label_general,
             display: :label_settings_topic_display_texts,
             authentication: :label_authentication,
             integrations: :label_integrations,
             projects: :label_project_plural,
             users: :label_user_plural,
             issues: :label_issue_plural,
             versions: :label_version_plural,
             time_tracking: :label_time_tracking,
             email: :field_mail,
             repositories: :label_repository_plural,
             search: :label_search,
             tags: :label_settings_topic_tags,
             wiki: :label_wiki,
             attendance: :label_settings_topic_attendance,
             automation: :label_settings_topic_automation,
             privacy: :label_settings_topic_privacy,
             help: :label_help,
             other_plugins: :label_settings_topic_other_plugins }.freeze

  # The topics of the tabs of the settings of Redmine, a tab without one gets
  # no tile (e.g. one a plugin adds)
  REDMINE_TAB_TOPICS = { general: :general,
                         display: :display,
                         authentication: :authentication,
                         integrations: :integrations,
                         projects: :projects,
                         users: :users,
                         issues: :issues,
                         timelog: :time_tracking,
                         attachments: :general,
                         notifications: :email,
                         mail_handler: :email,
                         repositories: :integrations }.freeze

  # The tile of a plugin with settings of Redmine, leading to them
  OtherPluginTile = Data.define :plugin, :label_text do
    def key = :settings
    def label = label_text
    def plugin_name = label_text
    def topic = :other_plugins
    def icon = 'plugins'
    def icon_plugin = nil
    def partial = nil
    def url = { controller: '/settings', action: 'plugin', id: plugin }
    def settings = {}
    def search_entries = []
    def search_terms = []
    def redmine_settings = nil
    def form? = false
    def available? = true
    def on_defaults? = false
  end

  # The tile of a tab of the settings of Redmine (e.g. "Redmine: Projects"):
  # no plugin provides it, it leads to the tab. The search finds the settings
  # on the tab by the partial of Redmine that shows them.
  RedmineTabTile = Data.define :tab, :tab_label, :tab_partial do
    def key = :"redmine_#{tab}"
    def plugin = nil
    def plugin_name = nil
    def label_text = ::I18n.t(:label_settings_tile_redmine, tab: ::I18n.t(tab_label))
    def label = label_text
    def topic = REDMINE_TAB_TOPICS.fetch tab
    def icon = 'settings'
    def icon_plugin = nil
    def partial = nil
    def url = { controller: '/settings', action: 'index', tab: }
    def settings = {}
    def search_entries = Additionals::RedmineSettingNames.search_entries(tab_partial)
    def search_terms = []
    def redmine_settings = tab
    def form? = false
    def available? = true
    def on_defaults? = false
  end

  class << self
    # Called in the setup of additionals, at boot and after every code reload
    def load!
      RedminePluginKit::Extensions.load! 'settings_tiles'
      @loaded = RedminePluginKit::Extensions.classes Base, key: :tile_id
      changed!
      @loaded.each { |tile| check! tile }
    end

    # For tests: a tile without a class file, e.g.
    #   SettingsTiles.register 'additionals', :test_wiki, label: :label_wiki, topic: :issues, partial: 'x'
    # label: [:locale_key] gets the name of the plugin; if, after_save and
    # in_use are lambdas for the class methods of a tile
    def register(plugin, key, label:, topic:, topic_label: nil, partial: nil, url: nil, icon: nil, icon_plugin: nil,
                 settings: {}, redmine_settings: nil, search_terms: [], if: nil, after_save: nil, in_use: nil)
      raise ArgumentError, "label of tile #{key} names the plugin with one locale key" if label.is_a?(Array) && label.size != 1

      tile = Class.new Base
      tile.plugin plugin
      tile.key key
      label.is_a?(Array) ? tile.label(label.first, with_plugin_name: true) : tile.label(label)
      tile.topic topic, label: topic_label
      tile.icon icon, plugin: icon_plugin if icon
      tile.partial partial if partial
      tile.url url if url
      tile.redmine_settings redmine_settings if redmine_settings
      tile.search_terms(*search_terms)
      settings.each { |name, definition| tile.setting name, **definition }
      define_test_methods(tile, condition: binding.local_variable_get(:if), after_save:, in_use:)
      test_tiles[[plugin.to_s, key.to_sym]] = tile
      changed!
      check! tile
    end

    def unregister(plugin, key)
      test_tiles.delete [plugin.to_s, key.to_sym]
      changed!
    end

    # The tile classes of all plugins, those of tests included. Read at
    # runtime only: the setup of a plugin may run before load!.
    def classes
      raise 'Settings tiles are read before SettingsTiles.load!' if @loaded.nil?

      @loaded.reject { |tile| test_tiles.key? [tile.plugin, tile.key] } + test_tiles.values
    end

    # The tiles that show, those of plugins with settings of Redmine included,
    # sorted by the label of their topic, then by their own label
    # The tiles of a tab of Redmine come first in their topic
    def all
      sorted plugin_tiles + redmine_tab_tiles
    end

    # The tiles of plugins that complement a tab of the settings of Redmine
    # (by its name, e.g. :projects), for the page of the tab
    def complementing(tab)
      sorted(plugin_tiles.select { |tile| tile.redmine_settings == tab.to_sym })
    end

    # The tiles a tile shares its tab of the settings of Redmine with, the
    # tile of that tab first; none for a tile that complements no tab
    def related(tile)
      tab = tile.redmine_settings
      return [] unless tab

      tiles = all.select { |other| other.redmine_settings == tab && !same_tile?(other, tile) }
      tiles.partition { |other| other.plugin.nil? }.flatten
    end

    # A tile that shows, nil for one unknown or not available
    def find(plugin, key)
      tile = classes.detect { |candidate| candidate.plugin == plugin.to_s && candidate.key == key.to_s.to_sym }
      tile if tile&.available?
    end

    # The plugins with tiles
    def plugins
      classes.to_set(&:plugin).to_a
    end

    # All tiles of a plugin, also those not available right now
    def of_plugin(plugin)
      classes.select { |tile| tile.plugin == plugin.to_s }
    end

    # The settings of all tiles of a plugin, kept until the tiles change: read
    # with every setting of the plugin
    def definitions(plugin)
      (@definitions ||= {})[plugin.to_s] ||= of_plugin(plugin).reduce({}) { |all, tile| all.merge tile.settings }.freeze
    end

    def label(tile)
      tile.label_text
    end

    # The texts the search finds a tile by without showing them: the name of
    # its plugin, its topic and the terms it declares
    def search_terms(tile)
      terms = tile.search_terms.map { |term| term.is_a?(Symbol) ? ::I18n.t(term) : term }
      terms.unshift topic_label(tile.topic)
      terms.unshift tile.plugin_name if tile.plugin_name
      terms.uniq
    end

    # All topics with the locale key of their label, those of plugins included
    def topics
      @topics ||= classes.each_with_object(TOPICS.dup) do |tile, topics|
        topics[tile.topic] ||= tile.topic_label_value if tile.topic_label_value
      end.freeze
    end

    def topic_label(topic)
      ::I18n.t topics.fetch(topic)
    end

    private

    def changed!
      @definitions = nil
      @topics = nil
      AdditionalsSetting.clear_cache
    end

    def check!(tile)
      raise ArgumentError, "#{tile}: tile without key" if tile.key.nil?
      raise ArgumentError, "unknown topic #{tile.topic.inspect} of tile #{tile.key}" unless topics.key? tile.topic
      raise ArgumentError, "tile #{tile.key} has a partial and a url" if tile.partial_value && tile.url
    end

    def test_tiles
      @test_tiles ||= {}
    end

    def define_test_methods(tile, condition:, after_save:, in_use:)
      tile.define_singleton_method(:available?) { condition.call ? true : false } if condition
      tile.define_singleton_method(:after_save) { |changes| after_save.call changes } if after_save
      tile.define_singleton_method(:in_use?) { in_use.call ? true : false } if in_use
    end

    def plugin_tiles
      (classes + other_plugin_tiles).select(&:available?)
    end

    def sorted(tiles)
      tiles.sort_by { |tile| [sort_key(topic_label(tile.topic)), tile.plugin.nil? ? 0 : 1, sort_key(label(tile))] }
    end

    def same_tile?(tile, other)
      tile.plugin == other.plugin && tile.key == other.key
    end

    # The tabs of the settings of Redmine with a topic, as tiles
    def redmine_tab_tiles
      SettingsController.helpers.administration_settings_tabs.filter_map do |tab|
        name = tab[:name].to_sym
        next unless REDMINE_TAB_TOPICS.key? name

        RedmineTabTile.new tab: name, tab_label: tab[:label], tab_partial: tab[:redmine_partial] || tab[:partial]
      end
    end

    # A plugin with settings of Redmine instead of extended ones (e.g. one of
    # another vendor) gets a tile to its settings page
    def other_plugin_tiles
      Redmine::Plugin.all.filter_map do |plugin|
        next if !plugin.configurable? || Additionals::ExtendedSettings.used_by?(plugin.id)

        OtherPluginTile.new plugin: plugin.id.to_s, label_text: plugin.name.to_s
      end
    end

    # In the alphabet of the language of the user: an accented letter sorts
    # with its base letter, case aside
    def sort_key(text)
      text.to_s.unicode_normalize(:nfkd).gsub(/\p{Mn}/, '').downcase
    end
  end
end
