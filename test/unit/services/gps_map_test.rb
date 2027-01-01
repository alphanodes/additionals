# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

class GpsMapTest < Additionals::TestCase
  def test_render_places_in_groups
    places = [{ name: '<b>Office</b>', lat: 48.1, lon: 11.5, groups: [0] }]
    html = Additionals::GpsMap.render ApplicationController.helpers,
                                      places:, groups: [{ name: 'Offices', color: '#2f6b4f' }], height: 400, label: 'Offices'
    map = Nokogiri::HTML.fragment(html).at_css '.gps-map'

    assert_equal ['<b>Office</b>', 48.1, 11.5, [0]], JSON.parse(map['data-gps-map-places-value']).first.values
    assert_equal 'Offices', JSON.parse(map['data-gps-map-groups-value']).first['name']
    assert_equal ['Offices', '--gps-map-height: 400px', '[]'], [map['aria-label'], map['style'], map['data-gps-map-points-value']]
  end

  def test_view_is_only_remembered_with_a_name
    named, unnamed = ['offices', nil].map do |remember|
      html = Additionals::GpsMap.render(ApplicationController.helpers, height: 400, remember:)
      Nokogiri::HTML.fragment(html).at_css '.gps-map'
    end

    assert_equal ['offices', 'Show all'], [named['data-gps-map-remember-value'], named['data-gps-map-show-all-value']]
    assert_nil unnamed['data-gps-map-remember-value']
  end

  def test_map_without_a_label
    html = Additionals::GpsMap.render ApplicationController.helpers, height: 400, label: ''

    assert_equal 'GPS', Nokogiri::HTML.fragment(html).at_css('.gps-map')['aria-label']
  end

  def test_available_with_a_map_to_offer
    assert_predicate Additionals::GpsMap, :available?

    with_plugin_settings 'additionals', gps_map_layers: [] do
      assert_not_predicate Additionals::GpsMap, :available?
    end
  end
end
