# Changelog

## 4.8.0

- `Additionals.visible_module?` tells global menu entries whether a module is enabled in a visible project, with one query per request for all modules; the issues, spent time, gantt, calendar and news entries of Redmine use it
- Extended settings: Administration » Extended settings shows the settings of plugins as tiles by topic (issues, users, projects, ...), the settings of additionals included, with a search for tiles, also by the name of their plugin, their topic and synonyms, and for single settings (those of Redmine included), the tabs of the Redmine settings as tiles and links between settings that belong together; its former settings page leads there (see `docs/extended-settings.md`)
- Plugins extend the REST API answers of Redmine and of other plugins, the issue list included, without copying its templates (see `docs/api-extensions.md`)
- Custom fields that refer to a record of a plugin can show on the page of this record how many entries use it, with a link to their list if the field is used as a filter (see `docs/back-references.md`)
- The project and time entry lists of the REST API load the enabled modules of their projects at once
- The dashboard API offers no `api_dashboard_show` hook anymore, API extensions take its place
- Custom fields with full text formatting in plugin forms follow the wiki toolbar of Redmine 7.1
- Works without jQuery UI, which Redmine 7.1 no longer loads; with Redmine 7.0, tooltips look as in Redmine 7.1, also for content loaded later (for plugins see `docs/tooltips-and-sorting.md`)
- Plugins show content that opens below its name with a shared style and without JavaScript (see `docs/collapsible-sections.md`)
- Fix forms of a page restored with the back button of the browser, which could not be sent again
- Fix select fields that showed other values than they sent after going back to a form or reloading it
- Pages open at the top if their first text field is out of sight, instead of scrolling down to it; the cursor only goes into a field that is visible
- With Redmine 7.1, notes and changes of plugin entries keep making their author and assignee watchers like issues
- With Redmine 7.1, its own macro button takes the place of the one of additionals and lists the same macros, without the hidden ones
- Texts with quotes or apostrophes, for example French translations, no longer show as `&#39;` or `&quot;` in Slim views that plugins insert into Redmine pages, nor `&` and other special characters as entities in text mails of plugins
- Exporting an issue or a wiki page as PDF no longer logs an error for every Deface override of its page
- Dashboards: names are unique per dashboard type and project, deleting a dashboard returns to its page
- Dashboards: the issues block of a project links the gantt chart of a plugin that replaces the one of Redmine, while that plugin is active
- Key figures above charts break long words of their label inside the figure instead of running over its border
- The macros `tabler`, `fa`, `iframe` and `projects` check the addresses of their links the way Redmine does for links in texts
- Security: dashboards of a type restricted to some users (e.g. administrators) can only be created by them
- Chart.js 4.6.5, Chart.js matrix 3.1.1, Chart.js sankey 0.27.0, Chart.js treemap 5.0.3
- The `gps` macro takes several named points as a block, one per line, and shows them on a map with `map=true` (Leaflet 1.9.4); the offered maps, an own map server and a layer with more places are settings
- Plugins can show places on a map with `Additionals::GpsMap`, in groups that can be turned on and off and with the last view remembered in the browser
- dhtmlxGantt is no longer included
- Assignee selection of an issue offers only members who may see the issues of its tracker again, as Redmine does; workflows no longer decide who is offered
- With Redmine 7.0, issues are scheduled around the holidays for everybody of a plugin that manages holidays, as with Redmine 7.1 around its non-working dates
- Plugins count working days with one company calendar (`Additionals::WorkingDays`): the non-working week days of Redmine, none with all seven set off as in Redmine, and the holidays for everybody
- Controllers ask `additionals_api_authenticated?` whether a request is signed in with REST API credentials, as Redmine takes them for pages and exports too, not only for `.json` and `.xml`
- Copy buttons can load their text on click (`clipboard_copy_button url:`), for values that must not be part of the page
- Controllers check the permission of an export with `additionals_export_requested?`, which takes the Accept header as Rails does for an address without extension
- The administration entry of the top menu is marked as selected on the start page of the administration
- Fix libraries loaded on demand by several elements of a page at once, of which some started before the library was there
- Fix the members macro in feeds, which failed for want of a partial in the format of the feed
- Fix variables of plugins that did not get their type: in `config/configuration.yml`, `0` or `"false"` turned a switch on; numbers as environment variable failed, like `API_LIMIT`

## 4.7.0

- Requires Redmine 7.0.4 or higher
- Select fields search faster and no longer clash with other plugins; user and group selects offer groups before typing
- Assignee selection offers the author of the latest note
- Dashboards: block settings are checked, query list blocks can change their query and columns, new chart blocks for any query
- A locked dashboard is unlocked with a click on its lock
- Treemap and sankey charts use the configured color scheme, legends and value tables are easier to read; the tooltip of the rest tile of a treemap names the number of merged entries
- Global search stays fast on large instances
- Formatted text with emoji or smiley support enabled renders several times faster
- Holidays of Redmine 7.1 apply in all plugins
- Issue attachments link to the note that added them (Redmine 7.1)
- Macros: fixes and new options for `vimeo`, `reddit`, `meteoblue`, `gmap`, `user`, `gps` and `recently_updated`; `tabler` renders filled icons such as `star-filled` as filled shapes
- Secondary text is darker for better readability
- All translations revised, German texts use the informal du
- Security: select fields, dashboards and macros only show what the user may see; admins no longer open private dashboards of other users; names, error messages and the values in notices (`flash_msg`) are escaped; with smileys or emojis enabled, escaped HTML in Markdown text no longer turns into markup (cross-site scripting)
- Deleting a project deletes its dashboards, deleting a user keeps their public dashboards
- Fix the links of the global search to the Redmine search page, which searched all projects instead of the current one
- Fix query list blocks with outdated content, invalid queries or on project dashboards, and the auto refresh of blocks
- Fix slow user and assignee selects with many project memberships
- Fix a cleared single select field keeping its old value
- Fix disabled project modules keeping their permissions until a restart
- Fix submenus of the top menu hidden behind an open select field
- Fix timelines of chart blocks in the time zone of the user
- Fix Mermaid diagrams in a collapsed block or a hidden tab, which showed as an empty picture once opened
- The configuration `select2_init_entries` (`SELECT2_INIT_ENTRIES`) is now called `autocomplete_entries` (`AUTOCOMPLETE_ENTRIES`)
- For plugin developers: dashboard blocks and global search providers are classes, the Select2 helpers are replaced by the select fields of additionals, mermaid diagrams are drawn with `AdditionalsMermaid.render` instead of `renderMermaidMacro`, see `docs/`
- Chart.js 4.6.2, mermaid 12.4.1

## 4.6.0

- Requires Redmine 7.0, Redmine 6.x support dropped
- Requires Ruby 3.3, MySQL 8.4 or PostgreSQL 16; MariaDB 11.8 supported
- Replace FontAwesome with Tabler SVG sprite icons, legacy values are still translated
- Add `{{tabler}}` macro (`{{fa}}` kept as alias) with `repeat` option
- Add JavaScript helpers `spriteIcon` and `spriteIconPath`
- Add Shelly, Victron and Zabbix icons to the icon picker
- Theme icons override core icons of `svg_icon_tag`
- Add priority color variables `--a-color-prio1` to `--a-color-prio3`
- Global search: tabs with hit counts, link to all results, missing types added, Enter opens the first hit
- Global search loads semantic provider results separately and passes scope and types to providers
- Global search fixes for id references, duplicate hits and quotes in values
- Bulk edit lists the validation errors of failed records
- Plugin settings fall back to the default of a missing setting
- Add attachment count column and filter for entities
- Assignee rules of core apply to all entities
- Issue attachments can be linked as `#attachments`
- Add `attribute_label`, `custom_field_value?` and `sidebar-attributes` style
- Add `limit` to the `recently_updated` macro
- Add extension point `wiki_pdf_before_content`
- Use native Loofah scrubbers of Redmine 7 for text formatting
- Restyle top menu submenus like Redmine 7
- select2 fields match the height of Redmine 7 form controls
- Assignee auto-watch uses the core preference
- Patches use `prepend` instead of `alias_method`
- Fix adding a dashboard block without page reload
- Fix avatar spacing next to names on detail pages
- `assert_locales_validness` accepts locale files of other locales
- d3plus updated to 4.3.0
- mermaid 12.0.0 support

## 4.5.0

- Add user scope to the core "user" custom field format
- Replace the `render_async` gem with a Stimulus controller
- Async blocks pause auto refresh while the browser tab is hidden
- Copy project dashboards when a project is copied
- Add option to include subproject news in the news block #164
- Remove `Additionals.time_zone_correct`
- Fix emoji shortcodes inside links #176
- Fix dashboard defaults migration without owner user #186
- Fix project information block on system default dashboards
- Fix dashboard columns on mobile viewports
- Fix PostgreSQL error of assignable principals sorted
- d3plus updated to 3.1.6
- mermaid 11.16.0 support

## 4.4.0

- Add global search modal (Cmd+K) with Redmine Core Fetcher and scope toggle
- Add GlobalSearch provider API with auto-discovery for plugins
- Add plugin setting to enable/disable global search
- Convert clipboard_feedback to Stimulus controller (jQuery removed)
- Convert sticky_header_goto_top to Stimulus controller (jQuery removed)
- Convert observeLiveSearchField to Stimulus controller (jQuery removed)
- Remove jQuery dependency from additionals.js (all functions now vanilla JS)
- Remove dead code: nativeEmojiSupport function
- Add Vitest test suite with 107 tests and GitHub Actions workflow
- Add dashboard copy feature with security check for editable permission #123
- Add dashboard lock/unlock actions to action menu
- Fix Textile RULES compatibility for Redmine Master where Filter class replaces Formatter
- d3plus updated to 3.1.4
- Chart.js updated to 4.5.1
- Chart.js Plugin matrix updated to 3.0.0
- mermaid 11.13.0 support
- add dhtmlxgantt 9.1.4
- remote d3.min library
- sortable.js updated to 1.15.7

## 4.3.0

- Redmine 6.0 support dropped
- Redmine 6.1 required
- Ruby 3.2 required
- mermaid 11.12.2 support
- recently_updated macro uses (i18n) title as default
- **BREAKING**: Removed clipboard.js library in favor of Redmine Core's native clipboard functionality
  - Removed `AdditionalsClipboardjsHelper`, `clipboard.min.js`, and `setClipboardJS()` function
  - Added `AdditionalsClipboardHelper` with `clipboard_copy_button()` and `render_text_with_clipboard()` methods
  - Uses Redmine Core's `copyToClipboard()` with visual feedback (available since Redmine 6.1)
  - Uses Redmine Core's i18n string `button_copy` instead of custom `label_copy_to_clipboard`
  - Plugins using clipboard functionality need to migrate (see README for migration guide)

## 4.2.0

- mermaid 11.12.0 support
- improve compatibility with other plugins #182
- Ukrainian translation provided, thanks to Victor Вовк!
- sortable.js added

## 4.1.0

- fix deface checksum for admin/info
- mermaid 11.6.0 support
- fix bug with project dashboard, if only one single project exists

## 4.0.0

- Support for Redmine 6
- Redmine 5 support dropped
- Gemify support dropped
- switch icons from fontawesome to tabler
- broken tradingview macro removed
- latest Chart.js support (version 4.4.7)
- Chart.js Plugin datalabels 2.2.0
- Chart.js Plugin annotation 3.0.1
- moment 2.30.1 support
- mermaid 11.4.1 support
- gps macro has been added
- add options for link to video with youtube macro
- add options for link to video with vimeo macro
- attachment_link macro has been added

## 3.4.0

- Move assign to me button to assign to block
- svg icons support for Redmine 6
- remove tooltip css style, which overwrote default redmine style

## 3.3.2

- Maintenance release
- Ruby 3.1 required
- Working on Tabler icons integration

## 3.2.0

- add option to hide issue attachments, if number of file is too high
- add option to auto watch issues, which assigned to me
- rubocop offenses has been fixed
- D3 7.9.0 support

## 3.1.0

- Fix missing label for view all documents
- Ruby 3 required

## 3.0.9

- Chart.js Plugin annotation 2.1.2 support
- Chart.js Plugin matrix 2.0.1 support
- D3 7.8.5 support
- d3plus 2.0.3 support
- Show author badge with notes
- Allow fast edit of description for a issue

## 3.0.8

- Mermaid 9.3.0 support
- Chart.js Plugin matrix 1.3.0 support
- D3 7.8.0 support

## 3.0.7

- D3 7.6.1 support
- Mermaid 9.1.7 support
- moment 2.29.4 support
- d3plus 2.0.2 support
- Chart.js Plugin matrix 1.2.0 support
- Chart.js Plugin datalabels 2.1.0 support

## 3.0.6

- D3 7.4.5 support
- Remove issue autowatch (this feature comes with Redmine 5)
- Remove feature custom top menu items (this was unmaintained for a long time)
- Drop feature "remove help" from top menu
- Add project filter for new_issue_message type
- Mermaid 9.1.2 support
- Switch from gemoji to tanuki_emoji
- Chart.js 3 support
- Add Chart.js matrix plugin
- Fix scope of users for select2 in projects
- Updated clipboardJS to 2.0.11
- Fixed auto assign issue to group member, if issue can be assigned to a group

## 3.0.5.2

- Fix refresh bug for async blocks for query lists

## 3.0.5.1

- Fix refresh bug for async blocks if settings change

## 3.0.5

- Mermaid 8.14.0 support
- D3 7.3.0 support
- Updated clipboardJS to 2.0.10
- d3plus 2.0.1 support
- introduce hooks controller_additionals_assign_to_me_before_save, controller_additionals_assign_to_me_after_save (see #127)
- introduce hooks controller_additionals_change_status_before_save, controller_additionals_change_status_after_save (see #127)
- Fix multiple asynchronous block loads

## 3.0.4

- Mermaid 8.13.6 support
- D3 7.2.1 support
- Ruby 2.6 is required
- Use redmine_plugin_kit gem as loader
- Move settings rake tasks and true?/false? to redmine_plugin_kit
- fixed default dashboard order for system default for specific project
- add rake task "redmine:additionals:reset_recently_dashboards" to reset recently used dashboards

## 3.0.3

- Ruby 2.7 warnings fixed
- Mermaid 8.11.5 support
- D3 7.0.1 support
- Remove issue macro, which is now supported by Redmine core
- new ticket message can be overwritten for projects
- fixed scope of public project dashboards for all projects
- FontAwesome 5.15.4 support
- Adjust integration of macro button, because of changed Redmine source <https://www.redmine.org/issues/31887>

## 3.0.2

- d3plus to v2.0.0-alpha.30 support
- Mermaid 8.9.2 support
- Bug fix for select2 loading without named field
- FontAwesome 5.15.3 support
- D3 6.6.2 support
- Fix news limit for welcome dashboard block
- Frensh translation updated, thanks to Brice BEAUMESNIL!
- clipboard.js updated to v2.0.8
- Ruby 2.5 is required

## 3.0.1

- Do not show "Assign to me" if assigned_to is disabled for tracker
- FontAwesome 5.15.1 support
- D3 6.3.1 support
- Mermaid 8.8.4 support
- add current_user as special login name for user macro (which shows current login user)
- add text parameter to user macro (which disable link to user)
- add asynchronous text block
- gemify plugin to use it with Gemfile.local or other plugins
- remove spam protection functionality
- Chart.js 2.9.4 support
- Allow overwrite mermaid theme and variables

## 3.0.0

- Introduce dashboards
- Redmine 4.1 or newer is required
- FontAwesome 5.14.0 support
- D3 6.1.1 support
- Mermaid 8.8.0 support
- d3plus to v2.0.0-alpha.29 support
- drop wiki header and footer settings

## 2.0.24

- FontAwesome 5.13.0 support
- Mermaid 8.4.8 support
- clipboard.js updated to v2.0.6
- fix for spam protection with invisible_captcha
- D3 5.16.0 support
- Ruby 2.4 is required

## 2.0.23

- members macro now supports with_sum option
- FontAwesome 5.12 support
- FontAwesome ajax search has been added
- Mermaid 8.4.6 support
- D3 5.15.0 support
- Drop nvd3 library
- Drop Chartjs stacked100 library
- Drop d3plus-hierarchy library
- Drop calendar macro
- Support private comments with issue macro
- Google Docs macro has been added
- Fix bug with Rack 2.0.8 or newer
- Drop Redmine 3.4 support
- Add Redmine 4.1 support
- Use view_layouts_base_body_top hook, which is available since Redmine 3.4
- Refactoring new hooks (without template)
- asciinema.org macro has been added - thanks to @kotashiratsuka
- Select2 4.0.13 support

## 2.0.22

- FontAwesome 5.11.2 support
- Mermaid 8.4.2 support
- Select2 4.0.12 support
- Chart.js 2.9.3 support
- Chart.js Plugin datalabels 0.7.0 support
- d3plus to v2.0.0-alpha.25
- Fix user visibility for members macro
- Fix user visibility for issue reports
- Drop ZeroClipboard library

## 2.0.21

- fix mail notification if issue author changed
- fix permission bug for closed issues with freezed mode
- Ruby 2.2.x support has been dropped. Use 2.3.x or newer ruby verion
- FontAwesome 5.9.0 support
- remove issue_close_with_open_children functionality, because this is included in Redmine 3.4.x #47 (thanks to @pva)
- add hierarchy support for projects macro #45
- select2 support
- bootstrap-datepicker 1.9.0 support

## 2.0.20

- support single process rake installation #40
- FontAwesome 5.8.0 support

## 2.0.19

- mermaid 8.0.0 support
- FontAwesome 5.7.1 support
- fixed close issue without permission
- create correct journal entry if issue status changed from sidebar #37
- create correct journal entry if issue has been 'assigned to me' from sidebar

## 2.0.18

- Performance improvement (#36)
- FontAwesome 5.6.3 support
- Fix problem from migrating from Redmine 3.x to Redmine 4 with lost settings

## 2.0.17

- Fix bug with undefined constant for tags
- add possibility to use custom date with date macro
- FontAwesome 5.6.0 support

## 2.0.16

- CSS fix for project macro
- More compatibility for autocomplete_users with other plugins (like redmine_contacts_helpdesk)
- Compatibility to wiking plugin (macro list)
- Add Spanish translation, thanks to @dktcoding!
- Wiki button for available macros
- replace permission hide-in-memberbox with "hide" as role setting - check your roles, if you used this permission!
- replace multiple current_date macros with one macro called date
- cleanup macros: if no data exists, macros is displayed instead of data
  (before some macros used error messages other hide message at all)

## 2.0.15

- FontAwesome 5.5.0 support
- Usability improvement for change author in issue formular
- options and permission for issue requires timelog to use status
- New option to freeze issues on close. With permission "edit closed issue" user can break this rule.
- Fix problem with help menu and other redmine plugins (compatibility problem with other plugins)
- Fix problem with disabled users and changing author for issues

## 2.0.14

- Change status is now compatible with redmine_agile
- Do not show sidebar for changing status, if edit_closed_issues permission is missing
- FontAwesome 5.3.1 support
- compatibility with plugin redmine_sudo and redmine_base_deface
- FontAwesome wiki macro has been added (called fa)
- Redmine.org issue and wiki page macro has been added
- Show macro list to all logged users at /help/macros
- Help menu, with more links to Redmine help pages (which can be used with other plugins, to assign additional entries)

## 2.0.13

- FontAwesome 5.2.0 support
- smiley support for markdown text_formatting
- new_issue macro with i18n support
- updated bootstrap-datepicker to v1.8.0
- updated d3plus to v2.0.0-alpha.17
- ruby 2.2.0 is required
- Redmine 3.4 is required
- support sidebar with non default wiki titles (thanks to @danielvijge)

## 2.0.12

- Provide d3 loader function
- More robust code for dealing with finding data

## 2.0.11

- i18n methods
- FontAwesome 5.0.13 support

## 2.0.10

- Remove bootstrap library
- compatibility with <https://www.redmine.org/plugins/issue_id>
- bug fix: issue and user macro uses absolute url in mailer notification
- Updated marmaid library to version 8.0.0-rc8
- Updated d3 library to 3.5.17
- Updated nvd3 library to latest 1.8.6
- FontAwesome 5.0.12 support
- Set default values for ui-tooltip css class
- ZeroClipboard updated to 2.3.0

## 2.0.9

- Updated bootstrap library to 4.0.0
- Drop angular_gantt library
- enables deface overwrite directory for all installed plugins (not only additionals)
- Updated d3plus to version v2.0.0-alpha.16
- add "Assign to me" to issues
- add "Status on sidebar" for issues
- add link to create new issue on user profile
- FontAwesome 5.0.8 support
- Add marmaid library

## 2.0.8

- Provide XLSX helper (and drop XLS helper)
- FontAwesome 5.0.6 support
- add list support for rake task setting_set

## 2.0.7

- FontAwesome 5.0.2 support
- Switching to SLIM template engine

## 2.0.6

- add rake tasks: drop_settings, setting_get and setting_set
- Updated nvd3 library to 1.8.6
- Updated angularjs libraries to v2.0.0-rc.1
- Wiki iframe macro integration has been added

## 2.0.5

- Redmine 3.4 bug fixes
- Helper function fa_icon renamed to font_awesome_icon because of conflicts with redmine_bootstrap_kit
- Cleanups deface overwrites
- add hook for user show
- Traditional Chinese support has been added (thanks to @archonwang)
- Wiki macro for weather with meteoblue has been added
- Wiki macro for google maps has been added
- Wiki macro for issues now supports display a comment and detect issue id and comment id from URL

## 2.0.4

- Add group_users macro
- Fix bug with REST-API and assigned_id for issues
- Use user name setting for sort order in macros
- Add invisible_captcha spam protection on registration form

## 2.0.3

- Allow remove watchers without re-adding it (only if author or assigned_user changed)
- Fix sort order of users for change author
- Add uninstall documentation
- Add option to disable autowatch issue at user level
- Fixed bug with recurring_tasks plugin and autowatch issues
- Add more unit tests

## 2.0.2

- Add option to add involved issue users automatically
- Add change issue author feature
- Fixed bug with Redmine 3.4.x and default assignee settings
- Refactoring patch include and wiki macros

## 2.0.1

- Simplified Chinese support has been added (thanks to @archonwang)
- Helper function fa_icon has been added
- Help menu item and MyPage menu item does not require application server restart anymore
- Redmine 3.4.x compatibility

## 2.0.0

- Redmine Tweaks has been renamed to additionals, because to resolve loading order problem of Redmine plugins
- Merge common_libraries plugin into additionals plugin
- Fontawesome support
- Redmine 3.0.x required

## 1.0.3

- TradingView macro support
- CryptoCompare macro support
- Reddit macro support
- Twitter macro improved with prefix image

## 1.0.2

- Smiley/Emoji legacy support

## 1.0.1

- Coding standard cleanups
- ruby 2.1.5 required or newer
- version bump

## 1.0.0

- user group support for issue auto assign
- optimize deface overwrite path
- drop remove latest projects support (because Redmine 3.2 has dropped latest projects)
- add permission for log time on closed issues - make sure you adjust our permissions!
- code cleanups and bug fixes
- restructure settings
- wiki pdf settings has been added
- updated documentation

## 0.5.8

- Fixed top menu items permissions for anonymous and non member #29
- Fixed bug with overwriting application handler, which cases problem with other plugins
- Tweaks link added to admin menu
- replaced user macro with {{user}} syntax (old syntax user#id is not supported anymore)
- more formats for user macro and avatar support
- rename list_users to members
- rename list_projects to projects
- new documentation on <https://redmine-tweaks.readthedocs.io>
- updated bootstrap-datepicker and fixed zh locale problem
- html validation error has been fixed
- remove garfield support (because there is no image source server available)
- slideshare wiki macro has been added
- issue wiki macro has been added
- autoassign issue if no assignee is selected
- n+1 query optimization

## 0.5.7

- Custom source URL for Garfield source
- Wiki footer bug fixed with missing line break at the end of page
- date period support for calendar macro
- Code cleanups

## 0.5.6

- Redmine 3.2.x compatibility
- user macro has been added (user#1 or user:admin)
- recently_updated has been added
- lastupdated_by has been added
- lastupdated_at has been added
- calendar macro support
- NoReferrer support has been added
- system information uptime and uname have been added
- twitter macro support
- gist macro support
- vimeo macro support

## 0.5.5

- dependency with deface (used to overview views)
- fixed garfield caching macro problem
- you can add content to overview page now (top and bottom)
- some content and view optimization (removed wiki_sidebar compatibility problems with other Redmine plugins)
- Code cleanups and refactoring

## 0.5.4

- issue rule added for closing issue with open sub issues
- issue rule added for status change
- issue rule added for assigned_to change

## 0.5.3

- Redmine 3.0.x and 3.1.x supported
- "New issue" link with list_projects macro
- Parameter syntax changed for list_users and list_projects macros (sorry for that)

## 0.5.2

- "Edit closed issue" permission has been added
- Permissions supported for top menu items

## 0.5.1

- "Hide role in memberbox" has been added

## 0.5.0

- Redmine 2.6.x compatibility
- URL fixes
- Garfield macro has been added

## 0.4.9

- added overview text field
- fix style for "goto top"
- added macro overview help page
- fix compatibility problems with sidebar and other plugins

## 0.4.8

- added youtube macro
- project guide subject can be defined for project overview page

## 0.4.7

- added jump to top link
- top menu item configuration has been added
- footer configuration (e.g. for imprint url) has been added

## 0.4.6

- initialize plugins settings now works with other plugins

## 0.4.5

- option to remove help menu item
- Redmine 2.4.1 required

## 0.4.4

- installation error fixed
- description update for link handling
- help url now opens in new windows
- sidebar error has been fixed, if no wiki page already exist

## 0.4.3

- global gantt and calendar bug fix

## 0.4.2

- no requirements of Wiki extensions plugin anymore

## 0.4.1

- Fix problem with my page permission

## 0.4.0

- First public release
