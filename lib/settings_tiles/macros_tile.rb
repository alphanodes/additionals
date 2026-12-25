# frozen_string_literal: true

module SettingsTiles
  class MacrosTile < AdditionalsTile
    key :macros
    label :label_macro_plural
    topic :display
    search_terms :label_wiki

    setting :hidden_macros_in_toolbar, type: :list
  end
end
