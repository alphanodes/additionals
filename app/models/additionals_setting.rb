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
  # The row of the settings of Redmine whose time of change tells all processes
  # to reload. It is no setting Redmine knows and never read as one.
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
    # its declaration. Read from the cache, without a query. An internal value
    # (a row no tile declares, written by the plugin itself, e.g. the time of
    # a run) is read the same way, without default.
    def value(plugin, name)
      name = name.to_sym
      stored = values(plugin)[name]
      stored.nil? ? defaults(plugin)[name] : stored
    end

    # The typed defaults of the declared settings of a plugin
    def defaults(plugin)
      plugin = plugin.to_s
      (@cached_defaults ||= {})[plugin] ||= begin
        definitions = SettingsTiles.definitions plugin
        schema = Additionals::SettingsSchema.new definitions
        definitions.to_h { |name, definition| [name, deep_freeze(stored_form(definition, schema[name].deep_dup))] }.freeze
      end
    end

    # Takes over the plugin settings of Redmine of a plugin, once, when it
    # changes to extended settings: only declared values that differ from
    # their default, and none of a setting stored here already. internal names
    # values no tile declares, taken over as they are. The stored row is read
    # itself: the plugin no longer registers its plugin settings with Redmine.
    def import_plugin_settings(plugin, internal: [])
      plugin = plugin.to_s
      raw = legacy_plugin_settings plugin
      return if raw.empty?

      definitions = SettingsTiles.definitions plugin
      legacy = Additionals::SettingsSchema.new definitions, {}, stored: raw
      stored = where(plugin:).pluck(:name)
      values = definitions.each_with_object({}) do |(key, definition), changed|
        next if stored.include?(key.to_s) || same_value?(definition, legacy[key], defaults(plugin)[key])

        changed[key] = legacy[key]
      end
      internal.map(&:to_sym).each do |key|
        values[key] = raw[key] unless raw[key].nil? || stored.include?(key.to_s)
      end
      write plugin, values, user: nil if values.any?
    end

    # The plugin settings of Redmine a plugin stored, read from their row: the
    # plugin no longer registers them, Redmine cannot read them. For the
    # takeover and for migrations older than it.
    def legacy_plugin_settings(plugin)
      raw = Setting.where(name: "plugin_#{plugin}").order(id: :desc).pick(:value)
      return {} if raw.blank?

      value = YAML.safe_load raw, permitted_classes: Rails.configuration.active_record.yaml_column_permitted_classes
      # Older versions of Redmine stored the parameters of the form as they were
      value = value.to_unsafe_h if value.is_a? ActionController::Parameters
      value.is_a?(Hash) ? value.to_h.symbolize_keys : {}
    rescue Psych::Exception => e
      Rails.logger.error "Plugin settings of #{plugin} cannot be read: #{e.message}"
      {}
    end

    # Writes the plugin settings of Redmine of a plugin into their row, for a
    # migration older than the takeover (it changes them, the takeover follows)
    def write_legacy_plugin_settings(plugin, values)
      name = "plugin_#{plugin}"
      value = values.to_h.deep_stringify_keys.to_yaml
      return if Setting.where(name:).update_all(value:, updated_on: Time.current).positive?

      insert_setting name, value, Time.current
    end

    # Runs the block with settings of a plugin changed and restores them
    # afterwards, e.g. for a task that needs features on. A plugin with
    # extended settings changes them here, declared ones typed, others as
    # internal values; any other plugin in its plugin settings of Redmine.
    def with_values(plugin, changes, &)
      plugin = plugin.to_s
      changes = changes.to_h.symbolize_keys
      return with_plugin_settings(plugin, changes, &) unless Additionals::ExtendedSettings.used_by? plugin

      saved = changes.keys.index_with { |key| values(plugin)[key] }
      write plugin, typed_changes(plugin, changes) if changes.any?
      yield
    ensure
      write plugin, saved if saved.present?
    end

    # The changes typed as the tiles declare them, internal values as they are
    def typed_changes(plugin, changes)
      definitions = SettingsTiles.definitions plugin
      declared = changes.slice(*definitions.keys)
      typed = Additionals::SettingsSchema.new(definitions, declared).typed_settings
      changes.merge typed.slice(*declared.keys)
    end

    # A list without a value is an empty choice, a hash compares by its keys as
    # strings (defaults of declarations have symbols, stored values strings)
    def same_value?(definition, value, other)
      comparable(definition, value) == comparable(definition, other)
    end

    # Stores the values of a plugin, nil resets a setting to its default.
    # Secrets (secret: in the declaration of their tile) are encrypted.
    def write(plugin, values, user: User.current)
      return if values.empty?

      plugin = plugin.to_s
      definitions = SettingsTiles.definitions plugin
      transaction do
        values.each do |name, value|
          setting = find_or_initialize_by plugin:, name: name.to_s
          setting.value = definitions.dig(name.to_sym, :secret) ? Redmine::Ciphering.encrypt_text(value) : value
          setting.user = user
          setting.save!
        end
        changed!
      end
    end

    def clear_cache
      @cached_values = nil
      @cached_defaults = nil
    end

    private

    # This process reads the values anew at once, other processes learn of a
    # change by the marker once it is committed. Within a transaction rolled
    # back, the values read meanwhile were never stored: read anew again.
    # Called within the transaction of the write, which an outer one joins.
    def changed!
      clear_cache
      transaction = connection.current_transaction
      transaction.after_commit do
        mark_changed
        clear_cache
      end
      transaction.after_rollback { clear_cache }
    end

    # Changes plugin settings of Redmine for the block, of a plugin without
    # extended settings. The name is a symbol: Redmine caches Setting.plugin_<id>
    # under it, a change by string would leave it stale.
    def with_plugin_settings(plugin, changes)
      name = :"plugin_#{plugin}"
      return yield if changes.empty? || !Setting.available_settings.key?(name.to_s)

      saved = Setting[name]
      begin
        # A copy of the stored hash changed, keys stay as the form stored them
        settings = saved.is_a?(Hash) ? saved.dup : ActiveSupport::HashWithIndifferentAccess.new
        changes.each { |key, value| settings[key] = value }
        Setting[name] = settings
        yield
      ensure
        Setting[name] = saved
      end
    end

    # A text compares blank and none alike: a blank text where the default is
    # none is no change
    def comparable(definition, value)
      case definition[:type]
      when :list then Array(value)
      when *Additionals::SettingsSchema::TEXT_TYPES then value.to_s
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
        secrets[plugin] ||= SettingsTiles.definitions(plugin).select { |_key, definition| definition[:secret] }
        value = decrypt plugin, name, value if secrets[plugin].key? name.to_sym
        (values[plugin] ||= {})[name.to_sym] = deep_freeze value
      end
      all_values.each_value(&:freeze).freeze
    end

    # A default reads like a stored value: a hash with string keys
    def stored_form(definition, value)
      definition[:type] == :hash && value.is_a?(Hash) ? value.deep_stringify_keys : value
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
    # counts as reset, the other settings stay readable. A wrong key does not
    # always raise: now and then the padding fits by chance and random bytes
    # come out, which are no valid text. Redmine returns the text as binary.
    def decrypt(plugin, name, value)
      text = Redmine::Ciphering.decrypt_text(value).dup
      return text if text.nil? || text.force_encoding(Encoding::UTF_8).valid_encoding?

      undecryptable plugin, name, 'no valid text'
    rescue OpenSSL::Cipher::CipherError => e
      undecryptable plugin, name, e.message
    end

    def undecryptable(plugin, name, reason)
      Rails.logger.error "Setting #{name} of #{plugin} cannot be decrypted: #{reason}"
      nil
    end

    # Redmine clears its cache of settings in a process once a setting changed
    # after it was last cleared there. The time is the next full second: the
    # column has no fractions of seconds in MySQL, a time cut down to the
    # second could lie before the last clearing in another process.
    def mark_changed
      changed_on = Time.current.change(usec: 0) + 1.second
      return if Setting.where(name: MARKER_SETTING).update_all(updated_on: changed_on).positive?

      # Not stored yet: a row of its own, past the validation of Redmine, which
      # takes only names it knows
      insert_setting MARKER_SETTING, '', changed_on
    end

    # Migrations of Redmine and plugins in one process can keep the columns of
    # the settings cached from before Redmine added updated_on
    def insert_setting(name, value, updated_on)
      Setting.reset_column_information unless Setting.column_names.include? 'updated_on'
      Setting.insert({ name:, value:, updated_on: })
    end
  end
end
