# frozen_string_literal: true

# A setting of a plugin, one row per setting: the value keeps its type (stored
# as JSON) and saving a setting touches its own row only, not the settings of
# the whole plugin as the plugin settings of Redmine do.
#
# A row is never deleted. Resetting a setting sets its value to nil, then the
# default of its declaration applies; a history of a setting keeps its row.
#
# Read once per process: the first read loads the values of all plugins with
# one query, later reads need none. After a change the cache is cleared in
# every process by the check Redmine does once per request anyway
# (Setting.check_cache), see write and Additionals::Patches::SettingPatch.
class AdditionalsSetting < ApplicationRecord
  # The setting of Redmine whose time of change tells all processes to reload
  MARKER_SETTING = 'plugin_additionals'

  belongs_to :user, optional: true

  serialize :value, coder: JSON

  validates :plugin, :name, presence: true
  validates :name, uniqueness: { scope: :plugin }

  before_destroy { throw :abort }

  class << self
    # The stored values of a plugin by name, secrets decrypted. A value nil was
    # reset to its default: unlike a setting never stored, no value of the
    # plugin settings of Redmine applies to it.
    def values(plugin)
      cached_values.fetch plugin.to_s, {}
    end

    # The value in effect of a declared setting: stored, else the default of
    # its declaration. Read from the cache, without a query.
    def value(plugin, name)
      name = name.to_sym
      stored = values(plugin)[name]
      stored.nil? ? defaults(plugin)[name] : stored
    end

    # The typed defaults of the declared settings of a plugin
    def defaults(plugin)
      plugin = plugin.to_s
      (@cached_defaults ||= {})[plugin] ||= begin
        definitions = Additionals::SettingsTiles.definitions plugin
        schema = Additionals::SettingsSchema.new definitions
        definitions.keys.index_with { |name| deep_freeze schema[name].deep_dup }.freeze
      end
    end

    # Takes over the plugin settings of Redmine of a plugin, once, when it
    # changes to extended settings: only declared values that differ from
    # their default, and none of a setting stored here already
    def import_plugin_settings(plugin)
      plugin = plugin.to_s
      name = "plugin_#{plugin}"
      return unless Setting.available_settings.key? name

      definitions = Additionals::SettingsTiles.definitions plugin
      legacy = Additionals::SettingsSchema.new definitions, {}, stored: Setting[name].presence.to_h.symbolize_keys
      stored = where(plugin:).pluck(:name)
      values = definitions.each_with_object({}) do |(key, definition), changed|
        next if stored.include?(key.to_s) || same_value?(definition, legacy[key], defaults(plugin)[key])

        changed[key] = legacy[key]
      end
      write plugin, values, user: nil if values.any?
    end

    # A list without a value is an empty choice, a hash compares by its keys as
    # strings (defaults of settings.yml have symbols)
    def same_value?(definition, value, other)
      comparable(definition, value) == comparable(definition, other)
    end

    # Stores the values of a plugin, nil resets a setting to its default.
    # Secrets (secret: in the declaration of their tile) are encrypted.
    def write(plugin, values, user: User.current)
      plugin = plugin.to_s
      definitions = Additionals::SettingsTiles.definitions plugin
      transaction do
        values.each do |name, value|
          setting = find_or_initialize_by plugin:, name: name.to_s
          setting.value = definitions.dig(name.to_sym, :secret) ? Redmine::Ciphering.encrypt_text(value) : value
          setting.user = user
          setting.save!
        end
      end
      mark_changed
      clear_cache
    end

    def clear_cache
      @cached_values = nil
      @cached_defaults = nil
    end

    private

    def comparable(definition, value)
      case definition[:type]
      when :list then Array(value)
      when :hash then value.to_h.deep_stringify_keys
      else value
      end
    end

    # Before the migration of additionals there is no table (db:create,
    # db:migrate, a plugin reading settings while booting): nothing is stored
    # yet, and nothing is cached, so the values are read once it exists
    def cached_values
      return @cached_values if @cached_values
      return {} unless RedminePluginKit::Loader.redmine_database_ready? table_name

      @cached_values = load_values
    end

    def load_values
      secrets = {}
      all_values = pluck(:plugin, :name, :value).each_with_object({}) do |(plugin, name, value), values|
        secrets[plugin] ||= Additionals::SettingsTiles.definitions(plugin).select { |_key, definition| definition[:secret] }
        value = decrypt plugin, name, value if secrets[plugin].key? name.to_sym
        (values[plugin] ||= {})[name.to_sym] = deep_freeze value
      end
      all_values.each_value(&:freeze).freeze
    end

    # Values are shared by all readers of the process: none may change them
    def deep_freeze(value)
      case value
      when Hash then value.transform_values { |entry| deep_freeze entry }.freeze
      when Array then value.map { |entry| deep_freeze entry }.freeze
      else value.freeze
      end
    end

    # A secret that cannot be decrypted (e.g. after a change of the cipher key)
    # counts as reset, the other settings stay readable
    def decrypt(plugin, name, value)
      Redmine::Ciphering.decrypt_text value
    rescue OpenSSL::Cipher::CipherError => e
      Rails.logger.error "Setting #{name} of #{plugin} cannot be decrypted: #{e.message}"
      nil
    end

    # Redmine clears its cache of settings in a process once a setting changed
    # after it was last cleared there. The time is the next full second: the
    # column has no fractions of seconds in MySQL, a time cut down to the
    # second could lie before the last clearing in another process.
    def mark_changed
      changed_on = Time.current.change(usec: 0) + 1.second
      return if Setting.where(name: MARKER_SETTING).update_all(updated_on: changed_on).positive?

      # Not stored yet: stored now with its current value, the defaults
      Setting.create! name: MARKER_SETTING, value: Setting.plugin_additionals, updated_on: changed_on
    end
  end
end
