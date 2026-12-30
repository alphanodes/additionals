/* global L */
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import { readFileSync } from 'fs';
import { resolve } from 'path';
import GpsMapController from '../../../assets/javascripts/controllers/gps_map_controller.js';

// The bundled Leaflet itself, evaluated as the browser does with a script
const source = readFileSync(resolve(__dirname, '../../../assets/javascripts/vendor/leaflet.js'), 'utf-8');

describe('GpsMapController', () => {
  let width;
  let resized;
  let ctx;

  beforeEach(() => {
    if (!window.L) { new Function(source).call(window); }
    globalThis.L = window.L;
    AdditionalsHelpers.loadLibrary = vi.fn(() => Promise.resolve());
    globalThis.ResizeObserver = class {
      constructor(callback) { resized = callback; }

      observe() {}

      disconnect() {}
    };

    document.body.innerHTML = '<div id="map"></div>';
    width = 0;
    const element = document.getElementById('map');
    Object.defineProperty(element, 'clientWidth', { get: () => width });
    Object.defineProperty(element, 'clientHeight', { get: () => (width ? 300 : 0) });

    ctx = Object.create(GpsMapController.prototype, {
      element: { value: element },
      pointsValue: { value: [
        { name: 'Parking', lat: 49.60199, lon: 11.59929, parking: true },
        { name: '<b>Wall</b>', lat: 49.597133, lon: 11.601983, parking: false },
      ] },
      layersValue: { value: [
        { name: '<b>One</b>', url: 'https://one.example/{z}/{x}/{y}.png', maxZoom: 19 },
        { name: 'Two', url: 'https://two.example/{z}/{x}/{y}.png', maxZoom: 17 },
      ] },
      overlayValue: { value: {}, writable: true },
      zoomInValue: { value: 'Larger' },
      zoomOutValue: { value: 'Smaller' },
    });
  });

  afterEach(() => { ctx.disconnect(); });

  it('draws the map once it is shown', async () => {
    await ctx.connect();
    resized();

    expect(AdditionalsHelpers.loadLibrary).toHaveBeenCalledWith('gps_map');
    expect(ctx.map).toBeUndefined();

    width = 800;
    resized();

    const { map } = ctx;

    expect(map.getBounds().contains([49.60199, 11.59929])).toBe(true);
    expect(map.getBounds().contains([49.597133, 11.601983])).toBe(true);

    resized();

    expect(ctx.map).toBe(map);
  });

  it('shows the points with their names as text and offers the layers', async () => {
    width = 800;
    await ctx.connect();
    resized();

    expect(ctx.element.querySelectorAll('.gps-map-parking')).toHaveLength(1);
    expect(ctx.element.querySelectorAll('.gps-map-point')).toHaveLength(1);
    expect(Array.from(ctx.element.querySelectorAll('.gps-map-label'), label => label.textContent))
      .toEqual(['Parking', '<b>Wall</b>']);
    expect(Array.from(ctx.element.querySelectorAll('.leaflet-control-layers-base label'), label => label.textContent.trim()))
      .toEqual(['<b>One</b>', 'Two']);
    expect(ctx.element.querySelector('.leaflet-control-zoom-in').title).toBe('Larger');
  });

  it('offers two maps with the same name', async () => {
    ctx.layersValue[1].name = ctx.layersValue[0].name;
    width = 800;
    await ctx.connect();
    resized();

    expect(ctx.element.querySelectorAll('.leaflet-control-layers-base input')).toHaveLength(2);
    expect(ctx.element.querySelectorAll('.leaflet-control-layers-base input:checked')).toHaveLength(1);
  });

  it('moves with a finger only between a tap into the map and one next to it', async () => {
    const { mobile } = L.Browser;
    L.Browser.mobile = true;
    try {
      width = 800;
      await ctx.connect();
      resized();

      expect(ctx.map.dragging.enabled()).toBe(false);

      ctx.map.fire('click');

      expect(ctx.map.dragging.enabled()).toBe(true);

      document.body.click();

      expect(ctx.map.dragging.enabled()).toBe(false);
    } finally {
      L.Browser.mobile = mobile;
    }
  });

  it('zooms with the wheel only after a click into the map', async () => {
    width = 800;
    await ctx.connect();
    resized();

    expect(ctx.map.scrollWheelZoom.enabled()).toBe(false);

    ctx.map.fire('click');

    expect(ctx.map.scrollWheelZoom.enabled()).toBe(true);

    ctx.map.fire('mouseout');

    expect(ctx.map.scrollWheelZoom.enabled()).toBe(false);
  });

  it('shows the places of the additional layer, their names on demand and only safe links', async () => {
    const place = (name, lat, lon, url) => ({
      type: 'Feature',
      geometry: { type: 'Point', coordinates: [lon, lat] },
      properties: { name, url, 'marker-color': '#2f6b4f' },
    });
    const features = [place('<i>Near</i>', 49.6, 11.6, '/wiki/Near'), place('Script', 49.6, 11.601, 'javascript:alert(1)')];
    globalThis.fetch = vi.fn(() => Promise.resolve({
      ok: true,
      json: () => Promise.resolve({ type: 'FeatureCollection', features }),
    }));
    ctx.overlayValue = { name: '<b>Places</b>', url: '/places.geojson' };
    width = 800;
    await ctx.connect();
    resized();
    await vi.waitFor(() => expect(ctx.element.querySelectorAll('path.leaflet-interactive')).toHaveLength(2));

    expect(fetch).toHaveBeenCalledWith('/places.geojson');
    expect(ctx.element.querySelector('.leaflet-control-layers-overlays').textContent.trim()).toBe('<b>Places</b>');
    expect(ctx.element.querySelector('path.leaflet-interactive').getAttribute('fill')).toBe('#2f6b4f');
    expect(ctx.element.querySelectorAll('.leaflet-tooltip:not(.gps-map-label)')).toHaveLength(0);

    ctx.map.eachLayer((layer) => { if (layer.feature?.properties.name === '<i>Near</i>') { layer.openPopup(); } });
    const link = ctx.element.querySelector('.leaflet-popup-content a');

    expect(link.textContent).toBe('<i>Near</i>');
    expect(link.href).toBe(`${window.location.origin}/wiki/Near`);
    expect(ctx.overlayLabel(features[1].properties).tagName).toBe('SPAN');
    expect(ctx.overlayLabel({ name: 'Broken', url: 'http://' }).tagName).toBe('SPAN');
  });

  it('draws nothing if it was removed while the library was loading', async () => {
    width = 800;
    const connected = ctx.connect();
    ctx.element.remove();
    await connected;

    expect(ctx.resizeObserver).toBeUndefined();
  });
});
