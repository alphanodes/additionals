# Extended Settings

*Administration » Extended settings* shows the settings of plugins as tiles, grouped by the topic they act on, not by the plugin they come from. A tile is what a plugin used to show as a tab of its plugin settings: a form of settings or a list of objects (e.g. checklist templates). A small icon names the plugin that provides the tile.

A plugin with tiles keeps its settings in the table `additionals_settings`, one row per setting, instead of the single hash of the plugin settings of Redmine (`Setting.plugin_<id>`).

## Registering Tiles

A plugin registers its tiles in its `setup`, once per tab or topic:

```ruby
tiles = Additionals::SettingsTiles
tiles.register plugin_id, :general,
               label: :label_checklist_plural, topic: :issues,
               icon: 'list-details', icon_plugin: 'additionals',
               partial: 'issue_checklists/settings/general',
               settings: { block_issue_closing: { type: :boolean },
                           sync_done_ratio: { type: :boolean } }
tiles.register plugin_id, :templates,
               label: :label_checklist_templates, topic: :issues,
               partial: 'issue_checklists/settings/templates'
```

| Option | Description |
| ------ | ----------- |
| `label` | Locale key, or a name that needs no translation (e.g. `'Google Maps'`). A tile is named after its content; the plugin name only where the tile is about the plugin itself (its menu entry, its help) |
| `topic` | Key of a topic (see below) |
| `partial` | The partial of the tile, e.g. the one of the former tab. It reads `@settings` as the plugin settings did |
| `settings` | The settings of the tile, declared as for [Settings Schema](settings-schema.md). Without settings the tile shows its partial without a form (a list of objects) |
| `icon`, `icon_plugin` | Icon of the sprite of Redmine, of a plugin with `icon_plugin` |
| `if` | Lambda: the tile shows only while it returns true (e.g. a quick start while it is active) |

The setup runs again after a reload of the code, registering the same tile again replaces it. A tab that mixes topics is split into partials per topic, one tile each.

## Topics

`Additionals::SettingsTiles::TOPICS` lists the topics several plugins share, in their order, following the tabs of the settings of Redmine where they fit. A topic of a single plugin is registered by that plugin, placed after a shared topic, with its label from the plugin:

```ruby
Additionals::SettingsTiles.register_topic :resources, label: :label_hrm_resource_planning, after: :working_time
```

## Reading Settings

The plugin extends `Additionals::ExtendedSettings` after `RedminePluginKit::PluginBase`:

```ruby
module RedmineIssueChecklists
  include RedminePluginKit::PluginBase
  extend Additionals::ExtendedSettings
end
```

`setting` and `setting?` then read declared settings from `AdditionalsSetting`: typed (`true` instead of `"1"`, `5` instead of `"5"`, a list as array of strings, a hash with string keys), with the `default` of their declaration. A setting no tile declares (e.g. a mark set by a migration) is read from the plugin settings of Redmine as before. The old settings page of the plugin (`/settings/plugin/<id>`) leads to the extended settings.

Values are read once per process: the first read loads the rows of all plugins with one query, later reads need none. Saving a tile marks the change in the settings of Redmine (`plugin_additionals`), so every process clears its cache with the check Redmine does once per request (`Setting.check_cache`); jobs run that check before they start.

## Storing

Saving a tile stores only what differs from the value in effect, and nothing that equals its default: a setting left at its default follows a later change of the default. A setting set back to its default is stored as `nil`. Rows are never deleted. A `secret` setting is encrypted with the `database_cipher_key` of Redmine.

Blank means the default, except for an `enum` that has `''` among its `values` (e.g. a menu entry hidden). A form sends every declared list of the tile empty first, so that a multiple select can be emptied.

## Changing a Plugin to Extended Settings

1. Register the tiles with the declaration of all settings of the plugin; split partials that mix topics.
2. Extend `Additionals::ExtendedSettings`.
3. Add a migration that takes over the plugin settings once: only values that differ from their default and are not stored yet. Name its class after the plugin, migrations of all plugins share one namespace:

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

4. Point links to the former tabs (e.g. after saving an object of a list) to the tile: `extended_setting_path(plugin_id, :templates)`. Pages of a list use `extended_settings_title plugin_id, :templates, title` for their heading.

## Tests

- `with_plugin_settings` changes the declared settings of a plugin with extended settings in `AdditionalsSetting`, others in the plugin settings of Redmine.
- `assert_settings_tiles_declare_their_fields plugin_id` (in a functional test of `AdditionalsSettingsController`) renders every tile of the plugin and fails for a field of its form that is not declared: saving a tile ignores an undeclared field without a hint.
