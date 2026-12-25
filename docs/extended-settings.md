# Extended Settings

*Administration » Extended settings* shows the settings of plugins as tiles, grouped by the topic they act on, not by the plugin they come from. A tile is what a plugin used to show as a tab of its plugin settings: a form of settings or a list of objects (e.g. checklist templates). A small icon names the plugin that provides the tile.

A plugin with tiles keeps its settings in the table `additionals_settings`, one row per setting, instead of the single hash of the plugin settings of Redmine (`Setting.plugin_<id>`).

## Tiles as Classes

A tile is a class in `lib/settings_tiles/` of its plugin, one file each, like the dashboard blocks (see `RedminePluginKit::Extensions`). The plugin declares the point in its `init.rb` with `loader.extends %w[settings_tiles]`; additionals loads the classes of all plugins in its setup (`SettingsTiles.load!`).

```ruby
# lib/settings_tiles/checklists_tile.rb
module SettingsTiles
  class ChecklistsTile < Base
    key :general
    label :label_checklist_plural
    topic :issues
    icon 'list-details', plugin: 'additionals'

    setting :block_issue_closing, type: :boolean
    setting :sync_done_ratio, type: :boolean
  end
end
```

| Declaration | Description |
| ----------- | ----------- |
| `key` | The tile in its address (`/admin/extended_settings/<plugin>/<key>`), unique within the plugin |
| `label` | Locale key or a name that needs no translation (e.g. `'Google Maps'`); `with_plugin_name: true` fills in the registered name of the plugin ("Help for Passwords"). A tile is named after its content; the plugin name only where the tile is about the plugin itself |
| `topic` | Key of a topic (see below); a topic of the plugin itself with the locale key of its label: `topic :db, label: :project_module_db` |
| `partial` | Only where it differs from the convention `<plugin>/settings/_<key>.html.slim`, the plugin without its prefix `redmine_` (`my_plugin/settings/_reminders.html.slim` for `redmine_my_plugin`). It reads `@settings` as the plugin settings did. The page has no `#settings.plugin-<id>` of Redmine around it: a text field gets its width from `size` or `.fixed-form` around it, not from CSS of the former settings page |
| `url` | Instead of a partial: a page of its own the tile leads to (e.g. a list with its own controller), as path or route hash |
| `setting` | A setting of the tile, declared as for [Settings Schema](settings-schema.md). Without settings the tile shows its partial without a form (a list of objects) |
| `list_defaults` | The default columns and totals of a list as the partial `additionals/settings_list_defaults` shows them: `list_defaults :entry, columns: %w[name updated_on]` (`totals: false` without totals, `list_default_totals` for totals only) |
| `icon` | Icon of the sprite of Redmine, of a plugin with `plugin:` |
| `search_terms` | What the search finds the tile by without showing it: `search_terms :label_roadmap, 'Kanban'`, locale keys or names that need no translation, see below |
| `redmine_settings` | The tab of the settings of Redmine the tile complements, by its name (`redmine_settings :projects`), see below |

What depends on the data is a class method: `available?` (the tile shows only while true, e.g. a quick start), `in_use?` (a tile that also manages records is set up once there are some, so it no longer shows grey as one with all settings on their defaults) and `after_save(changes)` (the changes of a save as `{ key => [old, new] }`, returns a warning to show or nil, e.g. to rebuild data).

The plugin of a tile is the one whose directory holds the file: its settings are stored for that plugin. File names are unique over all plugins (`issue_sla_tile.rb`, not `sla_tile.rb` in two plugins). What tiles of a plugin share (an icon, a topic of the plugin) goes into an abstract class of the plugin with `abstract!`. The help and the quick start of a plugin subclass `PluginHelpTile` and `PluginQuickstartTile` without declaring anything (partials `<plugin>/settings/_help` and `_quickstart`). A class body may not read the database: the classes are loaded at boot, also by `db:migrate`; a lambda of a setting may.

## Names of Settings and the Search

Every setting has a name: the `label:` of its declaration (a locale key or a text), by convention the locale key `label_<setting>`. The form helpers (`additionals_settings_checkbox`, ...) label a field with it, error messages of a save and the search use it, so a partial passes no `label:` of its own. A setting that is part of another one (e.g. the statuses of a rule) carries the name of that one; a field without a label of its own (e.g. columns of a list) is named after the text that introduces it on the form, e.g. the legend of its fieldset.

The search above the tiles filters them by their label while typing and, from two characters on, by the names of their settings: a tile kept by a setting lists it and leads to its field (`#setting-<key>`), which its page marks and focuses. A setting that does not exist in the context (`if:`) is not offered. With a single tile left, Enter opens it. The name of the plugin and the topic find a tile too, and so do its `search_terms`: synonyms, former names and technical terms somebody would look for. Up to three characters match them at the start of a word only. The tile does not show them, so declare only what its page is really about, take texts that are translated already, and leave out what its label or the name of a setting contains. The search is the Stimulus controller `additionals-tiles-search` (helper `additionals_tiles_search`, `autofocus: true` only where the search is what the page is for), usable for other tiles as well. A page with other tiles can offer those of the extended settings to its search only: rendered `hidden` with `additionals_settings_tile_search_data(tile, search_only: true)` as data. The page itself does so with the tiles its filters leave out: the search covers all tiles, and the filters (targets `filter`, `filtered` and `unfiltered`) give way while it does.

## Redmine and Related Settings

The tabs of the settings of Redmine are tiles as well ("Redmine: Projects"), first in their topic (`SettingsTiles::REDMINE_TAB_TOPICS`), without the icon of a plugin; they lead to the tab. Redmine keeps no list of the settings on a tab: `Additionals::RedmineSettingNames` reads them from the source of the partial of the tab (fields of the setting helpers of Redmine with their label or a label right before them, legends naming a setting), so the search finds them and leads to their field like to one of a tile. A field without a label of its own or with one built at runtime is left out. A tile that complements a tab declares it with `redmine_settings`. Below its page, "Need more settings?" lists that tab and the other tiles that complement it, across topics and plugins (`SettingsTiles.related`); the tab of Redmine lists the tiles below its own form (`SettingsHelperPatch`, which renders the partial of the tab unchanged within one of additionals). The breadcrumb of a tile names its topic and leads to the tiles of the topic.

## Topics

`SettingsTiles::TOPICS` lists the topics several plugins share. The page shows the topics and the tiles within a topic in the alphabet of the language of the user, an accented letter with its base letter. Plugins with settings of Redmine instead of extended ones (e.g. of another vendor) get a tile to their settings page in the topic `other_plugins`, without declaring anything.

## Reading Settings

The plugin extends `Additionals::ExtendedSettings` after `RedminePluginKit::PluginBase`:

```ruby
module RedmineIssueChecklists
  include RedminePluginKit::PluginBase
  extend Additionals::ExtendedSettings
end
```

`setting` and `setting?` then read declared settings from `AdditionalsSetting`: typed (`true` instead of `"1"`, `5` instead of `"5"`, a list as array of strings, a hash with string keys), with the `default` of their declaration. "Configure" in the list of plugins and the old settings page of the plugin (`/settings/plugin/<id>`) lead to the extended settings, filtered to the tiles of the plugin.

A value no tile declares is an internal value of the plugin (e.g. the marker of a migration, the time of a run): the plugin writes it with `write_setting`, `setting` reads it the same way, without default.

`write_setting` and `read_setting` are what `rake redmine_plugin_kit:setting_set` / `setting_get` (redmine_plugin_kit 1.1.2 and later) use for a plugin whose module answers them, e.g. a deployment setting a watermark: a declared setting is typed and checked as its tile declares it, an invalid value raises.

Values are read once per process: the first read loads the rows of all plugins with one query, later reads need none. Saving a tile marks the change in the settings of Redmine (`plugin_additionals`), so every process clears its cache with the check Redmine does once per request (`Setting.check_cache`); jobs run that check before they start.

## Storing

Saving a tile stores only what differs from the value in effect, and nothing that equals its default: a setting left at its default follows a later change of the default. A setting set back to its default is stored as `nil`. Rows are never deleted. A `secret` setting is encrypted with the `database_cipher_key` of Redmine.

Blank is a value of its own for a text (`string`, `text`): what the field shows applies, also empty (e.g. no company name). For any other type blank means the default, except for a setting declared `blank: true` (e.g. a number left empty to switch a feature off) and a blank value of the `values` of an `enum` (e.g. `''` for a menu entry hidden, `' '` as thousands delimiter). A form sends every declared list of the tile empty first, so that a multiple select can be emptied, and every hash with a mark (`_form`), so that its fields can all be removed.

## Changing a Plugin to Extended Settings

1. Write a tile class per tab or topic in `lib/settings_tiles/` with the declaration of all its settings, add `settings_tiles` to `loader.extends` in `init.rb`; split partials that mix topics. Remove `settings` from `init.rb`: the plugin registers no plugin settings with Redmine, "Configure" in the list of plugins leads to its tiles. Defaults belong in the declaration, the plugin needs no `config/settings.yml`.
2. Extend `Additionals::ExtendedSettings`.
3. Add a migration that takes over the plugin settings once: only values that differ from their default and are not stored yet, internal values named with `internal:`. It reads the stored row itself, Redmine no longer knows the setting. Name its class after the plugin, migrations of all plugins share one namespace:

   ```ruby
   class ImportChecklistExtendedSettings < ActiveRecord::Migration[7.2]
     def up
       AdditionalsSetting.import_plugin_settings 'redmine_issue_checklists'
     end

     def down
       # The plugin settings of Redmine stay in place, nothing to restore
     end
   end
   ```

   Redmine migrates plugins sorted by name: a plugin migrated before additionals (e.g. `additional_tags`) finds no table on the update that brings it. Its migration returns `unless table_exists? :additionals_settings`, the takeover of additionals then takes over the settings of additionals and of every plugin migrated before it. Every later plugin takes over in its own migration only: it runs after the older migrations of the plugin, a takeover by additionals before them would miss what they change.

   An older migration of the plugin that changed its plugin settings uses `AdditionalsSetting.legacy_plugin_settings` and `write_legacy_plugin_settings` instead of `Setting.plugin_<id>`, which no longer exists.

4. Point links to the former tabs (e.g. after saving an object of a list) to the tile: `extended_setting_path(plugin_id, :templates)`. Pages of a list use `extended_settings_title plugin_id, :templates, title` for their heading.

## Changing Settings for a While

`AdditionalsSetting.with_values plugin_id, changes { ... }` runs a block with settings of a plugin changed and restores them afterwards, e.g. for a task that needs features on. A plugin with extended settings changes them in `AdditionalsSetting` (declared ones typed, others as internal values), any other plugin in its plugin settings of Redmine.

## Tests

- `with_plugin_settings` changes the settings of a plugin with extended settings in `AdditionalsSetting`, of any other plugin in its plugin settings of Redmine.
- `assert_settings_tiles_declare_their_fields plugin_id` (in a functional test of `AdditionalsSettingsController`) renders every tile of the plugin and fails for a field of its form that is not declared: saving a tile ignores an undeclared field without a hint. It fails as well for a plugin that still registers `settings` in `init.rb`, and for a setting without a name or one whose name is not on its form. It fails for a text field without `size` outside of `.fixed-form` too, which the browser shows about 20 characters wide.
