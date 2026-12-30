# frozen_string_literal: true

module SettingsTiles
  class GpsMapsTile < AdditionalsTile
    key :gps_maps
    label :label_gps_maps
    topic :integrations
    icon 'map', plugin: 'additionals'
    search_terms 'OpenStreetMap', 'OpenTopoMap', 'BayernAtlas', 'Leaflet', 'GeoJSON', 'GPS'

    setting :gps_map_layers,
            type: :list,
            values: ->(_schema) { Additionals::GpsMapSettings.bundled_layer_options },
            default: Additionals::GpsMapSettings::DEFAULT_LAYERS
    setting :gps_map_server_name, type: :string
    setting :gps_map_server_url,
            type: :string,
            check: lambda { |value, _schema|
              I18n.t 'activerecord.errors.messages.invalid' unless Additionals::GpsMapSettings.valid_tile_url? value
            }
    setting :gps_map_server_attribution, type: :string
    setting :gps_map_overlay_name, type: :string
    setting :gps_map_overlay_url,
            type: :string,
            check: lambda { |value, _schema|
              I18n.t 'activerecord.errors.messages.invalid' unless Additionals::GpsMapSettings.valid_overlay_url? value
            }
  end
end
