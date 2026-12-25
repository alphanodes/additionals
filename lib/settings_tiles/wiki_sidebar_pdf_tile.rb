# frozen_string_literal: true

module SettingsTiles
  class WikiSidebarPdfTile < AdditionalsTile
    key :wiki
    label :label_settings_tile_wiki_sidebar_pdf
    topic :wiki
    search_terms 'Sidebar'

    setting :global_wiki_sidebar, type: :text
    setting :wiki_pdf_remove_title, type: :boolean
    setting :wiki_pdf_remove_attachments, type: :boolean
  end
end
