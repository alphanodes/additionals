# frozen_string_literal: true

module Additionals
  # The layers of the maps of the gps macro: the first one is shown, the
  # others are offered by the layer switch of the map
  module GpsMapSettings
    OSM_ATTRIBUTION = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'

    BUNDLED_LAYERS = {
      'osm' => { name: 'OpenStreetMap',
                 url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                 maxZoom: 19,
                 attribution: OSM_ATTRIBUTION },
      'topo' => { name: 'OpenTopoMap',
                  url: 'https://{s}.tile.opentopomap.org/{z}/{x}/{y}.png',
                  maxZoom: 17,
                  attribution: "#{OSM_ATTRIBUTION}, SRTM, &copy; <a href=\"https://opentopomap.org\">OpenTopoMap</a> (CC-BY-SA)" },
      # The standard map of BayernAtlas, which the link of the macro opens too.
      # Empty outside of Bavaria.
      'bayern' => { name: 'BayernAtlas',
                    url: 'https://wmtsod1.bayernwolke.de/wmts/by_webkarte/smerc/{z}/{x}/{y}',
                    maxZoom: 19,
                    attribution: '&copy; Datenquellen: <a href="https://geodatenonline.bayern.de">Bayerische Vermessungsverwaltung</a>, ' \
                                 'GeoBasis-DE / BKG 2023 &ndash; Daten verändert' }
    }.freeze

    DEFAULT_LAYERS = %w[osm topo].freeze

    # Leaflet fails to draw the map with any other placeholder
    TILE_PLACEHOLDERS = %w[z x y s r].freeze

    class << self
      def bundled_layer_options
        BUNDLED_LAYERS.map { |key, layer| [layer[:name], key] }
      end

      # An own map server comes first, it is there to be used, unless a page
      # asks for one of the offered maps. One no longer offered is ignored, so
      # turning it off breaks no page.
      def layers(first: nil)
        bundled = BUNDLED_LAYERS.slice(*Additionals.setting(:gps_map_layers))
        [bundled.delete(first), own_layer, *bundled.values].compact
      end

      # A GeoJSON file with more places, nil without one
      def overlay
        url = Additionals.setting(:gps_map_overlay_url).to_s
        return if url.blank? || !valid_overlay_url?(url)

        { name: Additionals.setting(:gps_map_overlay_name).presence || 'GeoJSON', url: }
      end

      def valid_tile_url?(url)
        return true if url.blank?

        placeholders = url.scan(/\{([^}]*)\}/).flatten
        url.match?(%r{\Ahttps?://[^/\s]+/\S*\z}i) &&
          (%w[z x y] - placeholders).empty? && (placeholders - TILE_PLACEHOLDERS).empty?
      end

      # A path of the same server or a full address
      def valid_overlay_url?(url)
        url.blank? || url.match?(%r{\A(?:https?://[^/\s]+)?/(?!/)\S*\z}i)
      end

      private

      def own_layer
        url = Additionals.setting(:gps_map_server_url).to_s
        return if url.blank? || !valid_tile_url?(url)

        { name: Additionals.setting(:gps_map_server_name).presence || url[%r{\Ahttps?://([^/:]+)}i, 1],
          url:,
          maxZoom: 19,
          # Leaflet takes the attribution for HTML
          attribution: ERB::Util.html_escape(Additionals.setting(:gps_map_server_attribution).to_s) }
      end
    end
  end
end
