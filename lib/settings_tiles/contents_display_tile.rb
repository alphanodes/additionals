# frozen_string_literal: true

module SettingsTiles
  class ContentsDisplayTile < AdditionalsTile
    key :display
    label :label_settings_tile_contents_display
    topic :display
    redmine_settings :display
    search_terms :label_login, 'Login', 'Sidebar'

    setting :account_login_bottom, type: :text
    setting :global_sidebar, type: :text
    setting :global_footer, type: :text
    setting :open_external_urls, type: :boolean, default: true
    setting :add_go_to_top, type: :boolean
    setting :emoji_support, type: :boolean
    setting :legacy_smiley_support, type: :boolean
    setting :remove_help, type: :boolean, if: ->(_schema) { !AdditionalsPlugin.active_hrm? }
    setting :global_search, type: :boolean
    setting :max_live_search_results, type: :integer, min: 1, max: 2000, default: 50
  end
end
