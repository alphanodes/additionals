# frozen_string_literal: true

require File.expand_path '../../../test_helper', __FILE__

class GpsMapSettingsTest < Additionals::TestCase
  SERVER_URL = 'https://tiles.example.com/{z}/{x}/{y}.png'

  def test_layers_by_default
    assert_equal %w[OpenStreetMap OpenTopoMap], Additionals::GpsMapSettings.layers.pluck(:name)
  end

  def test_map_of_bavaria_on_request
    with_plugin_settings 'additionals', gps_map_layers: %w[osm bayern] do
      assert_equal %w[OpenStreetMap BayernAtlas], Additionals::GpsMapSettings.layers.pluck(:name)
    end
  end

  def test_requested_map_comes_first
    with_plugin_settings 'additionals', gps_map_layers: %w[osm bayern], gps_map_server_name: 'Own', gps_map_server_url: SERVER_URL do
      assert_equal %w[BayernAtlas Own OpenStreetMap], Additionals::GpsMapSettings.layers(first: 'bayern').pluck(:name)
      assert_equal %w[Own OpenStreetMap BayernAtlas], Additionals::GpsMapSettings.layers(first: 'topo').pluck(:name)
    end
  end

  def test_own_server_comes_first_with_its_attribution_as_text
    with_plugin_settings 'additionals', gps_map_layers: %w[topo],
                                        gps_map_server_url: SERVER_URL,
                                        gps_map_server_attribution: '<b>Office</b>' do
      layers = Additionals::GpsMapSettings.layers

      assert_equal %w[tiles.example.com OpenTopoMap], layers.pluck(:name)
      assert_equal '&lt;b&gt;Office&lt;/b&gt;', layers.first[:attribution]
    end
  end

  def test_own_server_with_umlaut_and_port_is_named_by_its_host
    with_plugin_settings 'additionals', gps_map_server_url: 'https://karten.münchen.de:8080/{z}/{x}/{y}.png' do
      assert_equal 'karten.münchen.de', Additionals::GpsMapSettings.layers.first[:name]
    end
  end

  def test_overlay
    assert_nil Additionals::GpsMapSettings.overlay

    with_plugin_settings 'additionals', gps_map_overlay_name: 'Offices', gps_map_overlay_url: '/maps/offices.geojson' do
      assert_equal({ name: 'Offices', url: '/maps/offices.geojson' }, Additionals::GpsMapSettings.overlay)
    end
  end

  def test_valid_overlay_url
    assert Additionals::GpsMapSettings.valid_overlay_url?('/maps/offices.geojson')
    assert Additionals::GpsMapSettings.valid_overlay_url?('https://example.com/offices.geojson')
    assert_not Additionals::GpsMapSettings.valid_overlay_url?('//example.com/offices.geojson')
    assert_not Additionals::GpsMapSettings.valid_overlay_url?('javascript:alert(1)')
  end

  def test_valid_tile_url
    assert Additionals::GpsMapSettings.valid_tile_url?(SERVER_URL)
    assert_not Additionals::GpsMapSettings.valid_tile_url?('https://tiles.example.com/map.png')
    assert Additionals::GpsMapSettings.valid_tile_url?('https://{s}.example.com/{z}/{x}/{y}{r}.png')
    assert_not Additionals::GpsMapSettings.valid_tile_url?("#{SERVER_URL}?key={apikey}")
    assert_not Additionals::GpsMapSettings.valid_tile_url?('javascript:alert(1)//{z}{x}{y}')
  end
end
