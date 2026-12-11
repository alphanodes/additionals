# frozen_string_literal: true

module SettingsTiles
  class GoogleMapsTile < AdditionalsTile
    key :web_apis
    label 'Google Maps'
    topic :integrations

    setting :google_maps_api_key, type: :string
  end
end
