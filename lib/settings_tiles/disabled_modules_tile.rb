# frozen_string_literal: true

module SettingsTiles
  class DisabledModulesTile < AdditionalsTile
    key :disabled_modules
    label :label_disabled_modules
    topic :projects
    redmine_settings :projects

    setting :disabled_modules, type: :list
  end
end
