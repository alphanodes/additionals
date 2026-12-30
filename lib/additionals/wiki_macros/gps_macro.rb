# frozen_string_literal: true

module Additionals
  module WikiMacros
    module GpsMacro
      Point = Data.define :name, :lat, :lon do
        # Shown with the parking sign on the map. "Park" alone may be a park.
        def parking?
          name.to_s.match?(/\Apark(platz|plätze|en|ing)\b/i)
        end

        def to_map
          { name: name.to_s, lat: lat.to_f, lon: lon.to_f, parking: parking? }
        end
      end

      # "Parking 49.60199, 11.59929", the name is optional
      POINT_LINE = /\A(?:(?<name>.*\S)\s+)?(?<lat>-?\d{1,2}(?:\.\d+)?)\s*,\s*(?<lon>-?\d{1,3}(?:\.\d+)?)\z/
      DEFAULT_MAP_HEIGHT = 300
      MAP_HEIGHTS = (100..1000)

      class << self
        def parse_points(text)
          text.to_s.lines.map(&:strip).compact_blank.map do |line|
            match = POINT_LINE.match line
            raise "\"#{line}\" is not a point, expected: NAME LAT, LON" unless match && valid_position?(match[:lat], match[:lon])

            Point.new name: match[:name]&.delete_suffix(':'), lat: match[:lat], lon: match[:lon]
          end
        end

        def valid_position?(lat, lon)
          lat = Float lat, exception: false
          lon = Float lon, exception: false
          lat.present? && lon.present? && lat.abs <= 90 && lon.abs <= 180
        end

        # map=true or the height of the map in pixels, nil without a map
        def map_height(value)
          return if value.blank?
          return value.to_i.clamp MAP_HEIGHTS if value.to_i > 1

          DEFAULT_MAP_HEIGHT if RedminePluginKit.true? value
        end

        # The key of the map to show first, nil for the usual one
        def map_layer(value)
          return if value.blank?

          keys = GpsMapSettings::BUNDLED_LAYERS.keys
          keys.include?(value) ? value : raise("unknown map_layer used, available: #{keys.join ', '}")
        end

        def links(lat, lon, zoom: nil, layer: nil)
          osm_zoom = zoom.presence || 17
          links = {}
          links[:osm] = ['OSM',
                         "https://www.openstreetmap.org/?mlat=#{lat}&mlon=#{lon}#map=#{osm_zoom}/#{lat}/#{lon}"]
          links[:gmap] = ['Gmap',
                          "https://maps.google.com/?q=#{lat},#{lon}&data=!3m1!1e3"]
          if AdditionalsConf.with_system_default 'GPS_MACRO_WITH_BAVARIA_ONLY', type: 'bool', default: false
            bavaria_zoom = zoom.presence || 12
            layer = layer.presence || 'vt_standard'

            links[:bayern] = ['Bayern',
                              "https://geoportal.bayern.de/bayernatlas/?E=#{lat}&N=#{lon}&zoom=#{bavaria_zoom}&bgLayer=#{layer}&crosshair=marker"]
            links[:hike] = ['Wandern',
                            "https://geoportal.bayern.de/bayernatlas/?E=#{lat}&N=#{lon}&zoom=#{bavaria_zoom}&bgLayer=vt_wandern&crosshair=marker"]
          end
          links[:route] = [I18n.t(:label_route),
                           "https://www.google.com/maps/dir/?api=1&destination=#{lat},#{lon}"]
          links
        end

        def filter_links(links, service)
          return links if service.blank?

          raise 'unknown service used' unless links.key? service.to_sym

          links.slice service.to_sym
        end

        def render_links(view, links, name: nil)
          parts = ["#{name.presence || 'GPS'}:"]
          links.each_value { |link| parts << view.link_to_external(link.first, link.second) }
          view.tag.span view.safe_join(parts, ' '), class: 'gps'
        end

        # Only pages can draw a map, not mails, feeds and the PDF export
        def map_supported?(view)
          request = view.controller.try :request
          request.present? && (request.format&.html? || request.xhr?)
        end

        # The script comes with the map, so pages without one do not load it. It is
        # a module, which the browser runs once, however many maps a page has.
        def render_map(view, points, height, map_layer)
          view.safe_join [view.javascript_include_tag('controllers/gps_map_controller', plugin: 'additionals', type: 'module'),
                          map_tag(view, points, height, map_layer)]
        end

        def map_tag(view, points, height, map_layer)
          view.tag.div class: 'gps-map',
                       role: 'group',
                       aria: { label: points.filter_map(&:name).to_comma_list.presence || 'GPS' },
                       style: "--gps-map-height: #{height}px",
                       data: { controller: 'gps-map',
                               gps_map_points_value: points.map(&:to_map),
                               gps_map_layers_value: GpsMapSettings.layers(first: map_layer),
                               gps_map_overlay_value: GpsMapSettings.overlay || {},
                               gps_map_zoom_in_value: I18n.t(:text_zoom_in),
                               gps_map_zoom_out_value: I18n.t(:text_zoom_out) }
        end

        def render_points(view, points, height:, map_layer: nil, service: nil, zoom: nil, layer: nil)
          lines = points.map do |point|
            point_links = filter_links links(point.lat, point.lon, zoom:, layer:), service
            view.tag.div render_links(view, point_links, name: point.name)
          end
          lines << render_map(view, points, height, map_layer) if height && map_supported?(view) && GpsMapSettings.layers.any?
          view.tag.div view.safe_join(lines), class: 'gps-points'
        end
      end

      Redmine::WikiFormatting::Macros.register do
        desc <<-DESCRIPTION
    Display GPS coordinates with links to OpenStreetMap, Google Maps and a Google Maps route,
    on request with a map.

    With GPS_MACRO_WITH_BAVARIA_ONLY enabled, links to BayernAtlas (bayern) and its
    hiking map (hike) are added.

    Syntax:

    {{gps(LAT, LON [, zoom=ZOOM, service=SERVICE, layer=LAYER, name=NAME, map=MAP, map_layer=MAP_LAYER])}}

    or

    {{gps(lat=LAT, lon=LON [, zoom=ZOOM, service=SERVICE, layer=LAYER, name=NAME, map=MAP, map_layer=MAP_LAYER])}}

    or several points, one per line, the name is optional

    {{gps([map=MAP, map_layer=MAP_LAYER, zoom=ZOOM, service=SERVICE, layer=LAYER])
    NAME LAT, LON
    NAME LAT, LON
    }}

    Parameters:

      :param string lat: latitude of location
      :param string lon: longitude of location
      :param int zoom: zoom level of the links osm (default 17) and bayern (default 12), not of the map
      :param string service: show only this service: osm, gmap, route (hike, bayern if enabled)
      :param string layer: BayernAtlas background layer for bayern (default vt_standard)
      :param string name: with service: link text, without service: replaces the "GPS" prefix
      :param string map: true or a height in pixels (default 300) shows the points on a map,
        a point named Parking, Parkplatz or Parken gets a parking sign
      :param string map_layer: map to show first: osm, topo or bayern, if the settings offer it

    Examples:

      {{gps(49.56083, 11.56018)}}
      {{gps(49.56083, 11.56018, zoom=12)}}
      {{gps(49.56083, 11.56018, service=osm)}}
      {{gps(lat=49.56083, lon=11.56018, service=gmap, name=Office)}}
      {{gps(49.56083, 11.56018, name=Office, map=true)}}

      {{gps(map=400, map_layer=topo)
      Parking 49.60199, 11.59929
      Office 49.597133, 11.601983
      }}
        DESCRIPTION

        macro :gps do |_obj, args, text|
          args, options = extract_macro_options(args,
                                                :lat,
                                                :lon,
                                                :service,
                                                :name,
                                                :layer,
                                                :zoom,
                                                :map,
                                                :map_layer)

          gps = Additionals::WikiMacros::GpsMacro
          height = gps.map_height options[:map]
          map_layer = gps.map_layer options[:map_layer]
          style = options.slice :zoom, :layer

          points = gps.parse_points text
          next gps.render_points(self, points, height:, map_layer:, service: options[:service], **style) if points.any?

          lat = options[:lat].presence || args&.first
          lon = options[:lon].presence || args&.second

          if lat.blank? || lon.blank?
            raise 'The correct usage is {{gps(lat=LAT, lon=LON [, service=SERVICE, name=NAME, zoom=ZOOM, layer=LAYER, ' \
                  'map=MAP, map_layer=MAP_LAYER])}}'
          end

          if height
            points = gps.parse_points "#{options[:name]} #{lat}, #{lon}"
            next gps.render_points(self, points, height:, map_layer:, service: options[:service], **style)
          end

          links = gps.links(lat, lon, **style)
          if options[:service].present?
            link = gps.filter_links(links, options[:service]).values.first
            if options[:name].present?
              link_to_external options[:name], link.second
            else
              tag.span safe_join(['GPS:', link_to_external("#{lat},#{lon}", link.second)], ' '), class: 'gps'
            end
          else
            gps.render_links self, links, name: options[:name]
          end
        end
      end
    end
  end
end
