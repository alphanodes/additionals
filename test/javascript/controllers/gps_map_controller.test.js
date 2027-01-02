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
      ], writable: true },
      placesValue: { value: [], writable: true },
      groupsValue: { value: [], writable: true },
      layersValue: { value: [
        { name: '<b>One</b>', url: 'https://one.example/{z}/{x}/{y}.png', maxZoom: 19 },
        { name: 'Two', url: 'https://two.example/{z}/{x}/{y}.png', maxZoom: 17 },
      ] },
      overlayValue: { value: {}, writable: true },
      zoomInValue: { value: 'Larger' },
      zoomOutValue: { value: 'Smaller' },
      rememberValue: { value: '', writable: true },
      showAllValue: { value: 'Show all' },
    });
  });

  afterEach(() => {
    ctx.disconnect();
    localStorage.clear();
  });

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

  it('shows places in a layer for each group, one of several groups until the last is off', async () => {
    ctx.pointsValue.length = 0;
    ctx.groupsValue = [{ name: '<b>Cafe</b>', color: '#2f6b4f' }, { name: 'Restaurant', color: 'red;x' }];
    ctx.placesValue = [
      { name: '<i>Both</i>', lat: 49.6, lon: 11.6, url: '/contacts/1', details: ['<u>Street</u> 1'], groups: [0, 1] },
      { name: 'Cafe only', lat: 49.7, lon: 11.7, url: 'javascript:alert(1)', details: [], groups: [0] },
    ];
    width = 800;
    await ctx.connect();
    resized();
    const markers = () => Array.from(ctx.element.querySelectorAll('path.leaflet-interactive'), path => path.getAttribute('fill'));
    const labels = ctx.element.querySelectorAll('.leaflet-control-layers-overlays label');

    expect(markers()).toEqual(['#2f6b4f', '#2f6b4f', '#e03131']);
    expect(ctx.map.getBounds().contains([49.7, 11.7])).toBe(true);
    expect(Array.from(labels, label => label.textContent.trim())).toEqual(['<b>Cafe</b>', 'Restaurant']);

    labels[0].querySelector('input').click();

    expect(markers()).toEqual(['#e03131']);

    ctx.map.eachLayer((layer) => { if (layer.getPopup?.()) { layer.openPopup(); } });
    const popup = ctx.element.querySelector('.leaflet-popup-content');

    expect(popup.querySelector('a').href).toBe(`${window.location.origin}/contacts/1`);
    expect(popup.textContent).toBe('<i>Both</i><u>Street</u> 1');
  });

  it('shows places at the same spot with one marker, which tells about those turned on', async () => {
    ctx.pointsValue.length = 0;
    ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }, { name: 'Friend', color: '#1971c2' }];
    ctx.placesValue = [
      { name: 'One', lat: 49.6, lon: 11.6, groups: [0] },
      { name: 'Two', lat: 49.6, lon: 11.6, groups: [0] },
      { name: 'Three', lat: 49.6, lon: 11.6, groups: [1] },
    ];
    width = 800;
    await ctx.connect();
    resized();
    const names = () => {
      // Only the open one: a closed popup stays on the page while it fades out
      let popup;
      ctx.map.eachLayer((layer) => { if (layer.getPopup?.()) { popup = layer.openPopup().getPopup(); } });
      return Array.from(popup.getElement().querySelectorAll('strong'), name => name.textContent);
    };

    expect(ctx.element.querySelectorAll('path.leaflet-interactive')).toHaveLength(2);
    expect(names()).toEqual(['One', 'Two', 'Three']);

    ctx.map.closePopup();
    ctx.element.querySelectorAll('.leaflet-control-layers-overlays input')[1].click();

    expect(ctx.element.querySelectorAll('path.leaflet-interactive')).toHaveLength(1);
    expect(names()).toEqual(['One', 'Two']);
  });

  // Leaflet opens the tooltip on a click as well, and a tap sends both events at once
  describe('of a place and its popup, the tooltip', () => {
    let layers;

    const send = (layer, type) => layer.getElement().dispatchEvent(new MouseEvent(type, { bubbles: true }));
    const shown = () => layers.map(layer => [layer.isTooltipOpen(), layer.isPopupOpen()]);

    const drawMap = async () => {
      ctx.pointsValue.length = 0;
      width = 800;
      await ctx.connect();
      resized();
    };

    const findLayers = () => {
      layers = [];
      ctx.map.eachLayer((layer) => { if (layer.getPopup?.() && layer.getElement?.()) { layers.push(layer); } });
      return layers.length;
    };

    const sources = {
      places: async () => {
        ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6 }, { name: 'Two', lat: 49.7, lon: 11.7 }];
        await drawMap();
        findLayers();
      },
      'the additional layer': async () => {
        const features = [[11.6, 49.6], [11.7, 49.7]].map(coordinates => (
          { type: 'Feature', geometry: { type: 'Point', coordinates }, properties: { name: 'Place' } }
        ));
        globalThis.fetch = vi.fn(() => Promise.resolve({ ok: true, json: () => Promise.resolve({ type: 'FeatureCollection', features }) }));
        ctx.overlayValue = { name: 'Places', url: '/places.geojson' };
        await drawMap();
        await vi.waitFor(() => expect(findLayers()).toBe(2));
      },
    };

    it.each(Object.keys(sources))('gives way to the popup on a click (%s)', async (name) => {
      await sources[name]();
      send(layers[0], 'mouseover');

      expect(shown()).toEqual([[true, false], [false, false]]);

      send(layers[0], 'click');

      expect(shown()).toEqual([[false, true], [false, false]]);
    });

    it.each(Object.keys(sources))('stays away while the popup is open, but shows at other places (%s)', async (name) => {
      await sources[name]();
      send(layers[0], 'click');
      send(layers[0], 'mouseover');

      expect(shown()).toEqual([[false, true], [false, false]]);

      send(layers[0], 'mouseout');
      send(layers[1], 'mouseover');

      expect(shown()).toEqual([[false, true], [true, false]]);
    });

    it('comes back once the popup is closed', async () => {
      await sources.places();
      send(layers[0], 'click');
      ctx.map.closePopup();
      send(layers[0], 'mouseover');

      expect(shown()).toEqual([[true, false], [false, false]]);
    });
  });

  it.each([[800, true], [400, false]])('on a map of %i px the switch of the groups is open: %s', async (size, open) => {
    ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }];
    ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6, groups: [0] }];
    width = size;
    await ctx.connect();
    resized();

    expect(ctx.element.querySelectorAll('.leaflet-control-layers-expanded')).toHaveLength(open ? 1 : 0);
  });

  it('closes an open popup once a layer is turned off', async () => {
    ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }, { name: 'Friend', color: '#1971c2' }];
    ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6, groups: [0] }, { name: 'Two', lat: 49.6, lon: 11.6, groups: [1] }];
    width = 800;
    await ctx.connect();
    resized();
    const close = vi.spyOn(ctx.map, 'closePopup');
    ctx.element.querySelectorAll('.leaflet-control-layers-overlays input')[1].click();

    expect(close).toHaveBeenCalled();
  });

  it('opens a place with the keyboard and names it', async () => {
    ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6 }, { name: 'Two', lat: 49.6, lon: 11.6 }];
    width = 800;
    await ctx.connect();
    resized();
    const path = ctx.element.querySelector('path.leaflet-interactive');
    path.dispatchEvent(new Event('focus'));

    expect(path.getAttribute('tabindex')).toBe('0');
    expect(path.getAttribute('aria-label')).toBe('One, Two');

    path.dispatchEvent(new KeyboardEvent('keydown', { key: 'Tab' }));

    expect(ctx.element.querySelector('.leaflet-popup')).toBeNull();

    path.dispatchEvent(new KeyboardEvent('keydown', { key: 'Enter' }));

    expect(ctx.element.querySelector('.leaflet-popup-content').textContent).toBe('OneTwo');
  });

  it('shows further links of a place, only safe ones', () => {
    const links = [{ name: '<b>Route</b>', url: 'https://maps.example/?q=1' }, { name: 'Script', url: 'javascript:alert(1)' }];
    const popup = ctx.placeDetails({ name: 'One', details: [], links });
    const link = popup.querySelector('a');

    expect(popup.querySelectorAll('a')).toHaveLength(1);
    expect([link.textContent, link.href, link.target, link.rel]).toEqual(['<b>Route</b>', 'https://maps.example/?q=1', '_blank', 'noopener']);
  });

  it('limits the names of a tooltip', () => {
    const places = Array.from({ length: 12 }, (_, index) => ({ name: `<b>${index}</b>` }));
    const lines = Array.from(ctx.placeNames(places).children, line => line.textContent);

    expect(lines).toHaveLength(11);
    expect([lines[0], lines[10]]).toEqual(['<b>0</b>', '+ 2']);
  });

  it('draws a map without any place', async () => {
    ctx.pointsValue.length = 0;
    width = 800;
    await ctx.connect();
    resized();

    expect(ctx.map.getZoom()).toBe(1);
  });

  it('loads the additional layer again after a failure', async () => {
    const logged = vi.spyOn(console, 'error').mockImplementation(() => {});
    globalThis.fetch = vi.fn(() => Promise.resolve({ ok: false, status: 503, statusText: 'down' }));
    ctx.placesValue = [{ name: 'Office', lat: 49.6, lon: 11.6 }];
    ctx.overlayValue = { name: 'More', url: '/places.geojson' };
    width = 800;
    await ctx.connect();
    resized();
    const box = ctx.element.querySelector('.leaflet-control-layers-overlays input');
    box.click();
    await vi.waitFor(() => expect(logged).toHaveBeenCalledTimes(1));
    box.click();
    box.click();

    expect(fetch).toHaveBeenCalledTimes(2);

    await vi.waitFor(() => expect(logged).toHaveBeenCalledTimes(2));
    logged.mockRestore();
  });

  it('shows places without groups and loads the additional layer only on demand', async () => {
    globalThis.fetch = vi.fn(() => Promise.resolve({
      ok: true,
      json: () => Promise.resolve({ type: 'FeatureCollection', features: [] }),
    }));
    ctx.placesValue = [{ name: 'Office', lat: 49.6, lon: 11.6 }];
    ctx.overlayValue = { name: 'More', url: '/places.geojson' };
    width = 800;
    await ctx.connect();
    resized();

    expect(ctx.element.querySelectorAll('path.leaflet-interactive')).toHaveLength(1);
    expect(fetch).not.toHaveBeenCalled();

    ctx.element.querySelector('.leaflet-control-layers-overlays input').click();

    expect(fetch).toHaveBeenCalledWith('/places.geojson');
  });

  it('tells about a library that cannot be loaded and draws nothing', async () => {
    const logged = vi.spyOn(console, 'error').mockImplementation(() => {});
    AdditionalsHelpers.loadLibrary = vi.fn(() => Promise.reject(new Error('offline')));
    await ctx.connect();

    expect(logged).toHaveBeenCalledTimes(1);
    expect(ctx.resizeObserver).toBeUndefined();

    logged.mockRestore();
  });

  it('observes its size once, until it is removed', async () => {
    const observe = vi.spyOn(globalThis.ResizeObserver.prototype, 'observe');
    const stop = vi.spyOn(globalThis.ResizeObserver.prototype, 'disconnect');
    await Promise.all([ctx.connect(), ctx.connect()]);

    expect(observe).toHaveBeenCalledTimes(1);

    ctx.disconnect();

    expect(stop).toHaveBeenCalledTimes(1);
  });

  describe('the part of the map shown first', () => {
    const fitted = async () => {
      width = 800;
      const fit = vi.spyOn(L.Map.prototype, 'fitBounds');
      try {
        await ctx.connect();
        resized();
        return fit.mock.calls[0];
      } finally {
        fit.mockRestore();
      }
    };

    it('has all points and places, with room for the labels of points', async () => {
      ctx.placesValue = [{ name: 'Far', lat: 50.5, lon: 12.5 }];
      const [positions, { padding }] = await fitted();

      expect(positions).toEqual([[49.60199, 11.59929], [49.597133, 11.601983], [50.5, 12.5]]);
      expect(padding).toEqual([45, 45]);
      expect(ctx.map.getBounds().contains([50.5, 12.5])).toBe(true);
    });

    it('has less space around places, which have no labels', async () => {
      ctx.pointsValue.length = 0;
      ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6 }, { name: 'Two', lat: 49.7, lon: 11.7 }];
      const [, { padding }] = await fitted();

      expect(padding).toEqual([20, 20]);
    });

    it('shows the surroundings of a single place', async () => {
      ctx.pointsValue.length = 0;
      ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6 }];
      await fitted();

      expect(ctx.map.getZoom()).toBe(16);
    });
  });

  describe('with places of several groups at the same spot', () => {
    const markers = () => {
      const found = [];
      ctx.map.eachLayer((layer) => { if (layer instanceof L.CircleMarker) { found.push(layer); } });
      return found;
    };
    const turnOff = index => ctx.element.querySelectorAll('.leaflet-control-layers-overlays input')[index].click();

    beforeEach(async () => {
      ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }, { name: 'Friend', color: '#1971c2' }];
      ctx.placesValue = [
        { name: 'One', lat: 49.6, lon: 11.6, groups: [0] },
        { name: 'Two', lat: 49.6, lon: 11.6, groups: [1] },
        { name: 'Alone', lat: 49.7, lon: 11.7, groups: [0] },
      ];
      width = 800;
      await ctx.connect();
      resized();
    });

    it('has a larger marker there', () => {
      expect(markers().map(marker => marker.getRadius())).toEqual([11, 11, 8]);
    });

    it('names only those turned on, in the tooltip and for screen readers', () => {
      const names = () => {
        const [marker] = markers();
        marker.openTooltip();
        const tooltip = Array.from(marker.getTooltip().getElement().firstChild.children, line => line.textContent);
        marker.closeTooltip();
        marker.getElement().dispatchEvent(new Event('focus'));
        return [tooltip, marker.getElement().getAttribute('aria-label')];
      };

      expect(names()).toEqual([['One', 'Two'], 'One, Two']);

      turnOff(1);

      expect(names()).toEqual([['One'], 'One']);
    });
  });

  it('opens a place with the space bar, which does not scroll the page', async () => {
    ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6 }];
    width = 800;
    await ctx.connect();
    resized();
    const path = ctx.element.querySelector('path.leaflet-interactive');
    const event = new KeyboardEvent('keydown', { key: ' ', cancelable: true });
    path.dispatchEvent(event);

    expect(path.getAttribute('role')).toBe('button');
    expect(event.defaultPrevented).toBe(true);
    expect(ctx.element.querySelector('.leaflet-popup-content').textContent).toBe('One');
  });

  it('shows a place of an unknown group in the color of places', async () => {
    ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }];
    ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6, groups: [7] }];
    width = 800;
    await ctx.connect();
    resized();

    expect(ctx.element.querySelector('path.leaflet-interactive').getAttribute('fill')).toBe('#e03131');
  });

  it('shows the color of a group in the switch of the layers', async () => {
    ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }];
    ctx.placesValue = [{ name: 'One', lat: 49.6, lon: 11.6, groups: [0] }];
    width = 800;
    await ctx.connect();
    resized();

    expect(ctx.element.querySelectorAll('.leaflet-control-layers-overlays .gps-map-swatch')).toHaveLength(1);
  });

  it('sets off markers and swatches of light colors with a dark rim', async () => {
    ctx.groupsValue = [{ name: 'Gym', color: '#f3ecb6' }, { name: 'Cafe', color: '#2f6b4f' }];
    ctx.placesValue = [{ name: 'A', lat: 49.5, lon: 11.5, groups: [0] }, { name: 'B', lat: 49.6, lon: 11.6, groups: [1] }];
    width = 800;
    await ctx.connect();
    resized();

    expect(Array.from(ctx.element.querySelectorAll('path.leaflet-interactive'), path => [path.getAttribute('fill'), path.getAttribute('stroke')]))
      .toEqual([['#f3ecb6', '#495057'], ['#2f6b4f', '#fff']]);
    expect(Array.from(ctx.element.querySelectorAll('.gps-map-swatch'), swatch => swatch.classList.contains('gps-map-swatch-light')))
      .toEqual([true, false]);
  });

  it.each([
    ['#ffffff', '#495057'],
    ['#fff', '#495057'],
    ['#ff0', '#495057'],
    ['#23dbbe', '#495057'],
    ['#fd73fe', '#fff'],
    ['#e8590c', '#fff'],
    ['#00f', '#fff'],
    ['#000000', '#fff'],
  ])('gives a marker in %s the rim %s', (fill, rim) => {
    expect(ctx.overlayStyle({ 'marker-color': fill })).toMatchObject({ fillColor: fill, color: rim });
  });

  it('takes only a color for the places of the additional layer', () => {
    expect(ctx.overlayStyle({ 'marker-color': '#2f6b4f' }).fillColor).toBe('#2f6b4f');
    expect(ctx.overlayStyle({ 'marker-color': 'url(#x)' }).fillColor).toBe('#495057');
    expect(ctx.overlayStyle(null).fillColor).toBe('#495057');
  });

  it('keeps the switch closed without groups and on a touch screen', async () => {
    const open = () => ctx.element.querySelectorAll('.leaflet-control-layers-expanded').length;
    width = 800;
    await ctx.connect();
    resized();

    expect(open()).toBe(0);

    ctx.disconnect();
    ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }];
    const { mobile } = L.Browser;
    L.Browser.mobile = true;
    try {
      await ctx.connect();
      resized();

      expect(open()).toBe(0);
    } finally {
      L.Browser.mobile = mobile;
    }
  });

  describe('with a remembered view', () => {
    const show = async () => {
      await ctx.connect();
      resized();
    };
    const again = async () => {
      ctx.disconnect();
      await show();
    };
    const view = () => [ctx.map.getCenter().lat.toFixed(2), ctx.map.getCenter().lng.toFixed(2), ctx.map.getZoom()];

    beforeEach(() => {
      width = 800;
      ctx.rememberValue = 'cafes';
    });

    it('starts where the user left the map', async () => {
      await show();

      expect(localStorage).toHaveLength(0);

      ctx.map.setView([49.5, 11.4], 9, { animate: false });
      await again();

      expect(view()).toEqual(['49.50', '11.40', 9]);
    });

    it('shows all again and forgets the view', async () => {
      await show();
      const start = view();
      ctx.map.setView([49.5, 11.4], 9, { animate: false });
      ctx.element.querySelector('.gps-map-show-all').click();

      expect(view()).toEqual(start);
      expect(localStorage).toHaveLength(0);
    });

    describe('with places in groups', () => {
      const SOUTH = { name: 'South', lat: 49, lon: 11 };
      const MIDDLE = { name: 'Middle', lat: 49.5, lon: 11.5 };
      const NORTH = { name: 'North', lat: 51, lon: 13 };

      // The places in the map after the given groups were turned off
      const shownWithout = async (groups, places) => {
        ctx.pointsValue = [];
        ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }, { name: 'Restaurant', color: '#1971c2' }];
        ctx.placesValue = places;
        await show();
        groups.forEach(index => ctx.element.querySelectorAll('.leaflet-control-layers-overlays input')[index].click());
        ctx.element.querySelector('.gps-map-show-all').click();
        return places.filter(({ lat, lon }) => ctx.map.getBounds().contains([lat, lon])).map(({ name }) => name);
      };

      it('shows all places of the groups that are on', async () => {
        const places = [{ ...SOUTH, groups: [1] }, { ...MIDDLE, groups: [1] }, { ...NORTH, groups: [0] }];

        expect(await shownWithout([0], places)).toEqual(['South', 'Middle']);
      });

      it('shows a place as long as one of its groups is on', async () => {
        const places = [{ ...SOUTH, groups: [1] }, { ...MIDDLE, groups: [0, 1] }, { ...NORTH, groups: [0] }];

        expect(await shownWithout([0], places)).toEqual(['South', 'Middle']);
      });

      it('shows places without a group in any case', async () => {
        const places = [{ ...SOUTH, groups: [1] }, MIDDLE, { ...NORTH, groups: [0] }];

        expect(await shownWithout([0], places)).toEqual(['South', 'Middle']);
      });

      it('shows all places with all groups on or off', async () => {
        const places = [{ ...SOUTH, groups: [1] }, { ...NORTH, groups: [0] }];

        expect(await shownWithout([], places)).toEqual(['South', 'North']);

        ctx.disconnect();

        expect(await shownWithout([0, 1], places)).toEqual(['South', 'North']);
      });

      it('stays where it is when a group is turned off', async () => {
        ctx.groupsValue = [{ name: 'Cafe', color: '#2f6b4f' }];
        ctx.placesValue = [{ ...NORTH, groups: [0] }];
        await show();
        const start = view();
        ctx.element.querySelector('.leaflet-control-layers-overlays input').click();

        expect(view()).toEqual(start);
      });
    });

    it('shows all after a zoom that is still running', async () => {
      await show();
      const start = view();
      ctx.map.fire('zoomstart');
      ctx.element.querySelector('.gps-map-show-all').click();
      ctx.map.setView([49.5, 11.4], 9, { animate: false });

      expect(view()).toEqual(start);
      expect(localStorage).toHaveLength(0);
    });

    it('does not take a new size of the page for a move of the user', async () => {
      await show();
      width = 500;
      window.dispatchEvent(new Event('resize'));
      await new Promise((done) => { setTimeout(done, 50); });
      resized();
      // Leaflet reports the move of its own resize 200 ms later
      await new Promise((done) => { setTimeout(done, 300); });

      expect(ctx.map.getSize().x).toBe(500);
      expect(localStorage).toHaveLength(0);
    });

    it('has a named button, which neither jumps nor activates the map', async () => {
      await show();
      const button = ctx.element.querySelector('.gps-map-show-all');
      const event = new MouseEvent('click', { bubbles: true, cancelable: true });
      button.dispatchEvent(event);

      expect([button.title, button.getAttribute('aria-label')]).toEqual(['Show all', 'Show all']);
      expect(event.defaultPrevented).toBe(true);
      expect(ctx.map.scrollWheelZoom.enabled()).toBe(false);
    });

    it('works without the storage of the browser', async () => {
      const refuse = () => { throw new DOMException('denied', 'SecurityError'); };
      const refused = ['getItem', 'setItem', 'removeItem'].map(name => vi.spyOn(Storage.prototype, name).mockImplementation(refuse));
      try {
        await show();
        const start = view();
        ctx.map.setView([49.5, 11.4], 9, { animate: false });
        ctx.showAll();

        expect(view()).toEqual(start);
        refused.forEach(call => expect(call).toHaveBeenCalled());
      } finally {
        refused.forEach(call => call.mockRestore());
      }
    });

    it('shows all with a broken view', async () => {
      await show();
      const start = view();
      localStorage.setItem('gps-map-cafes', '{"lat": "x"}');
      await again();

      expect(view()).toEqual(start);
    });

    it('keeps no view and offers no button without a name', async () => {
      ctx.rememberValue = '';
      await show();
      ctx.map.setView([49.5, 11.4], 9, { animate: false });

      expect(localStorage).toHaveLength(0);
      expect(ctx.element.querySelector('.gps-map-show-all')).toBeNull();
    });
  });

  it('draws nothing if it was removed while the library was loading', async () => {
    width = 800;
    const connected = ctx.connect();
    ctx.element.remove();
    await connected;

    expect(ctx.resizeObserver).toBeUndefined();
  });
});
