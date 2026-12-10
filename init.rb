# frozen_string_literal: true

loader = RedminePluginKit::Loader.new plugin_id: 'additionals'

Redmine::Plugin.register :additionals do
  name 'Additionals'
  author 'AlphaNodes GmbH'
  description 'Customizing Redmine, providing dashboards, wiki macros and other functions for better usability.' \
              ' As well as acting as a library/function provider for other Redmine plugins'
  version Additionals::VERSION
  author_url 'https://alphanodes.com/'
  url 'https://github.com/alphanodes/additionals'

  # The settings are extended settings (see docs of additionals): Redmine offers
  # "Configure" in the plugin list only with a partial, the page leads there
  settings default: loader.default_settings,
           partial: 'additionals/settings/general'

  permission :show_hidden_roles_in_memberbox, {}
  permission :set_system_dashboards,
             {},
             require: :loggedin,
             read: true
  permission :share_dashboards,
             { dashboards: %i[index new create edit update destroy lock unlock] },
             require: :member,
             read: true
  permission :save_dashboards,
             { dashboards: %i[index new create edit update destroy lock unlock] },
             require: :loggedin,
             read: true

  project_module :issue_tracking do
    permission :edit_closed_issues, {}
    permission :edit_issue_author, {}
    permission :change_new_issue_author, {}
    permission :issue_timelog_never_required, {}
  end

  # the Redmine version of all plugins built on additionals is checked here
  requires_redmine version_or_higher: '7.0.4'

  menu :admin_menu,
       :extended_settings,
       { controller: 'additionals_settings', action: 'index' },
       caption: :label_extended_settings,
       plugin: 'additionals',
       html: { class: 'icon' },
       icon: 'additionals'
end

RedminePluginKit::Loader.persisting do
  Redmine::AccessControl.include Additionals::Patches::AccessControlPatch
  Redmine::AccessControl.singleton_class.prepend Additionals::Patches::AccessControlClassPatch

  # Hooks
  loader.load_model_hooks!
end
