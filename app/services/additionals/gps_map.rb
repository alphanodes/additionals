# frozen_string_literal: true

module Additionals
  # A map of points and places as HTML, drawn by gps_map_controller.js.
  #
  # A point is always labeled. A place shows its name and details on demand, so
  # a map can hold many of them, and belongs to the groups with its indexes in
  # groups. Each group is a layer of its own to turn on and off.
  #
  #   places: [{ name: 'Office', lat: 48.1, lon: 11.5, url: '/offices/1',
  #              details: ['Main street 1'], groups: [0],
  #              links: [{ name: 'Website', url: 'https://example.com' }] }]
  #   groups: [{ name: 'Offices', color: '#2f6b4f' }]
  #
  # With remember, a name for the map, the browser keeps the part of the map the
  # user moved to and shows it the next time, with a button to show all again.
  module GpsMap
    class << self
      def available?
        GpsMapSettings.layers.any?
      end

      # The script comes with the map, so pages without one do not load it. It is
      # a module, which the browser runs once, however many maps a page has.
      def render(view, height:, points: [], places: [], groups: [], label: nil, map_layer: nil, remember: nil)
        data = { controller: 'gps-map',
                 gps_map_points_value: points,
                 gps_map_places_value: places,
                 gps_map_groups_value: groups,
                 gps_map_layers_value: GpsMapSettings.layers(first: map_layer),
                 gps_map_overlay_value: GpsMapSettings.overlay || {},
                 gps_map_zoom_in_value: I18n.t(:text_zoom_in),
                 gps_map_zoom_out_value: I18n.t(:text_zoom_out) }
        if remember
          data[:gps_map_remember_value] = remember
          data[:gps_map_show_all_value] = I18n.t :label_show_all
        end

        view.safe_join [view.javascript_include_tag('controllers/gps_map_controller', plugin: 'additionals', type: 'module'),
                        view.tag.div(class: 'gps-map',
                                     role: 'group',
                                     aria: { label: label.presence || 'GPS' },
                                     style: "--gps-map-height: #{height}px",
                                     data:)]
      end
    end
  end
end
