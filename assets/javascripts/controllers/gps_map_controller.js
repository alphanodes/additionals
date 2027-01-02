/* global L */
import { Controller } from '@hotwired/stimulus';

const OVERLAY_COLOR = '#495057';
const PLACE_COLOR = '#e03131';
const RIM = '#fff';
const DARK_RIM = '#495057';
// A white rim does not set off a marker with less contrast to white
const MIN_RIM_CONTRAST = 2;
const TOOLTIP_NAMES = 10;
const SMALL_MAP = 600;
const SHOW_ALL_ICON = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M4 9V4h5M15 4h5v5M20 15v5h-5M9 20H4v-5"/></svg>';

// Map of the gps macro and of places, see Additionals::GpsMap. Leaflet is only loaded on pages with such a map.
class GpsMapController extends Controller {
  static values = {
    points: Array,
    places: Array,
    groups: Array,
    layers: Array,
    overlay: Object,
    zoomIn: String,
    zoomOut: String,
    remember: String,
    showAll: String,
  };

  async connect() {
    try {
      await AdditionalsHelpers.loadLibrary('gps_map');
    } catch (error) {
      console.error('Failed to load the map library:', error);
      return;
    }
    // Removed or connected again while the library was loading
    if (!this.element.isConnected || this.resizeObserver) { return; }

    // A map in a collapsed block or hidden tab has no size to fit its points
    // into, it is drawn once it is shown
    this.resizeObserver = new ResizeObserver(() => this.resize());
    this.resizeObserver.observe(this.element);
  }

  disconnect() {
    this.resizeObserver?.disconnect();
    this.resizeObserver = null;
    document.removeEventListener('click', this.onPageClick);
    this.map?.remove();
    this.map = null;
  }

  resize() {
    if (!this.element.clientWidth) { return; }

    if (this.map) {
      // Moves the map, but not by the user
      this.withoutRemembering(() => this.map.invalidateSize());
    } else {
      this.draw();
    }
  }

  draw() {
    // The page has to scroll past the map: the wheel and a finger only move
    // it after a click or tap into it
    this.map = L.map(this.element, {
      zoomControl: false,
      scrollWheelZoom: false,
      dragging: !L.Browser.mobile,
      // The ResizeObserver does it, without taking it for a move of the user
      trackResize: false,
    });
    L.control.zoom({ zoomInTitle: this.zoomInValue, zoomOutTitle: this.zoomOutValue }).addTo(this.map);
    L.control.scale({ imperial: false }).addTo(this.map);
    this.addLayers();
    this.pointsValue.forEach(point => this.addPoint(point));
    this.showStart();

    this.map.on('click', () => this.activate(true));
    this.map.on('mouseout', () => this.activate(false));
    // A finger never leaves the map, it taps next to it
    this.onPageClick = (event) => { if (!this.element.contains(event.target)) { this.activate(false); } };
    document.addEventListener('click', this.onPageClick);
  }

  showStart() {
    const view = this.rememberValue ? this.rememberedView() : null;
    if (view) {
      this.map.setView([view.lat, view.lon], view.zoom);
    } else {
      this.fitAll();
    }
    if (!this.rememberValue) { return; }

    this.addShowAll();
    this.map.on('zoomstart', () => { this.zooming = true; });
    this.map.on('moveend', () => {
      this.zooming = false;
      this.rememberView();
    });
  }

  // Leaflet finishes an animated zoom in any case, which would undo it
  showAll() {
    if (this.zooming) {
      this.map.once('moveend', () => this.showAll());
      return;
    }

    this.withoutRemembering(() => this.fitAll());
    this.forgetView();
  }

  // Places of layers turned off do not count, unless nothing else is left. The
  // labels of points need room next to them, places have none
  fitAll() {
    const shown = [...this.pointsValue, ...this.shownPlaces()];
    const positions = (shown.length ? shown : this.placesValue).map(({ lat, lon }) => [lat, lon]);
    if (!positions.length) {
      this.map.setView([0, 0], 1);
      return;
    }

    const padding = this.pointsValue.length ? 45 : 20;
    this.map.fitBounds(positions, { padding: [padding, padding], maxZoom: 16, reset: true });
  }

  shownPlaces() {
    return this.spots.flat().filter(({ layers }) => this.layersShown(layers)).map(({ place }) => place);
  }

  layersShown(layers) {
    return layers.some(({ layer }) => this.map.hasLayer(layer));
  }

  addShowAll() {
    const control = L.control({ position: 'topleft' });
    control.onAdd = () => {
      const bar = L.DomUtil.create('div', 'leaflet-bar');
      const button = L.DomUtil.create('a', 'gps-map-show-all', bar);
      button.href = '#';
      button.title = this.showAllValue;
      button.setAttribute('role', 'button');
      button.setAttribute('aria-label', this.showAllValue);
      button.innerHTML = SHOW_ALL_ICON;
      L.DomEvent.disableClickPropagation(bar);
      L.DomEvent.on(button, 'click', (event) => {
        L.DomEvent.preventDefault(event);
        this.showAll();
      });
      return bar;
    };
    control.addTo(this.map);
  }

  withoutRemembering(move) {
    this.movedByScript = true;
    try {
      move();
    } finally {
      this.movedByScript = false;
    }
  }

  // The view is kept in the browser, which may refuse its storage: the map then
  // starts with all places
  get storageKey() {
    return `gps-map-${this.rememberValue}`;
  }

  rememberedView() {
    try {
      const view = JSON.parse(localStorage.getItem(this.storageKey));
      return view && [view.lat, view.lon, view.zoom].every(Number.isFinite) ? view : null;
    } catch {
      return null;
    }
  }

  rememberView() {
    if (this.movedByScript) { return; }

    const { lat, lng } = this.map.getCenter();
    try {
      localStorage.setItem(this.storageKey, JSON.stringify({ lat, lon: lng, zoom: this.map.getZoom() }));
    } catch { /* no storage */ }
  }

  forgetView() {
    try {
      localStorage.removeItem(this.storageKey);
    } catch { /* no storage */ }
  }

  addLayers() {
    const layers = this.layersValue.map(({ name, url, ...options }) => ({ name, layer: L.tileLayer(url, options) }));
    layers[0]?.layer.addTo(this.map);
    const groups = this.addPlaces();
    const overlay = this.overlayValue.url ? this.addOverlay() : null;
    if (layers.length < 2 && !overlay && !groups.length) { return; }

    // Added one by one, as two maps may have the same name. The switch of
    // Leaflet takes the names for HTML.
    // On a small map the open switch would cover the popups
    const small = L.Browser.mobile || this.element.clientWidth < SMALL_MAP;
    const control = L.control.layers(null, null, { collapsed: !groups.length || small });
    layers.forEach(({ name, layer }) => control.addBaseLayer(layer, escapeHtml(name)));
    groups.forEach(({ name, color, layer }) => control.addOverlay(layer, groupLabel(name, color)));
    if (overlay) { control.addOverlay(overlay, escapeHtml(this.overlayValue.name)); }
    control.addTo(this.map);
  }

  // A layer for each group. A place of several groups has a marker in each, so
  // it stays on the map until the last of them is turned off. Places at the same
  // spot share their markers, else only the top one could be clicked.
  addPlaces() {
    const groups = this.groupsValue.map(({ name, color }) => ({ name, color: safeColor(color, PLACE_COLOR), layer: L.layerGroup() }));
    const ungrouped = L.layerGroup();
    const spots = new Map();
    this.placesValue.forEach((place) => {
      const placed = (place.groups ?? []).map(index => groups[index]).filter(Boolean);
      const layers = placed.length ? placed : [{ color: PLACE_COLOR, layer: ungrouped }];
      const key = `${place.lat},${place.lon}`;
      spots.set(key, [...(spots.get(key) ?? []), { place, layers }]);
    });
    this.spots = [...spots.values()];
    this.spots.forEach((spot) => {
      const colors = new Map(spot.flatMap(({ layers }) => layers.map(({ layer, color }) => [layer, color])));
      colors.forEach((color, layer) => this.placeMarker(spot, color).addTo(layer));
    });
    [...groups.map(({ layer }) => layer), ungrouped].forEach(layer => layer.addTo(this.map));
    // An open popup would still tell about the places of a layer turned off
    this.map.on('overlayadd overlayremove', () => this.map.closePopup());
    return groups;
  }

  // Tells about the places of the spot whose layers are on
  placeMarker(spot, color) {
    const { lat, lon } = spot[0].place;
    const shown = () => spot.filter(({ layers }) => this.layersShown(layers)).map(({ place }) => place);
    const list = (build) => {
      const element = document.createElement('div');
      element.append(...shown().map(build));
      return element;
    };

    const marker = L.circleMarker([lat, lon], { ...markerStyle(color), radius: spot.length > 1 ? 11 : 8 });
    marker.on('add', () => this.allowKeyboard(marker, () => shown().map(({ name }) => name).join(', ')));
    marker
      .bindTooltip(() => this.placeNames(shown()))
      .bindPopup(() => list(place => this.placeDetails(place)), { maxHeight: 250 });
    return popupReplacesTooltip(marker);
  }

  // Leaflet draws the marker as a path, which only the mouse could open. Its name
  // is set on focus, as it depends on the layers turned on by then.
  allowKeyboard(marker, name) {
    const path = marker.getElement();
    path.setAttribute('tabindex', '0');
    path.setAttribute('role', 'button');
    path.addEventListener('focus', () => path.setAttribute('aria-label', name()));
    path.addEventListener('keydown', (event) => {
      if (!['Enter', ' '].includes(event.key)) { return; }

      event.preventDefault();
      marker.openPopup();
    });
  }

  // A tooltip cannot be scrolled, the popup lists all
  placeNames(places) {
    const element = document.createElement('div');
    const names = places.slice(0, TOOLTIP_NAMES).map(({ name }) => name);
    if (places.length > TOOLTIP_NAMES) { names.push(`+ ${places.length - TOOLTIP_NAMES}`); }
    names.forEach((name) => {
      const line = document.createElement('div');
      line.textContent = name;
      element.append(line);
    });
    return element;
  }

  placeDetails({ name, url, details, links }) {
    const popup = document.createElement('div');
    popup.className = 'gps-map-place';
    const title = document.createElement('strong');
    title.append(this.overlayLabel({ name, url }));
    popup.append(title);
    (details ?? []).forEach((detail) => {
      const line = document.createElement('div');
      line.textContent = detail;
      popup.append(line);
    });
    (links ?? []).forEach((link) => {
      const line = document.createElement('div');
      const label = this.overlayLabel(link);
      if (label.href) { Object.assign(label, { className: 'external', target: '_blank', rel: 'noopener' }); }
      line.append(label);
      popup.append(line);
    });

    return popup;
  }

  // More places from a GeoJSON file, with the properties name, url and
  // marker-color (simplestyle). Their names only show up on demand, as the map
  // below often has the same name already. On a map of places they are only
  // offered, and loaded once they are turned on.
  addOverlay() {
    const overlay = L.geoJSON(null, {
      pointToLayer: (feature, position) => L.circleMarker(position),
      style: ({ properties }) => this.overlayStyle(properties),
      onEachFeature: ({ properties }, layer) => {
        if (!properties?.name) { return; }

        layer.bindTooltip(this.overlayLabel({ name: properties.name })).bindPopup(this.overlayLabel(properties));
        popupReplacesTooltip(layer);
      },
    });
    overlay.once('add', () => this.loadOverlay(overlay));
    if (!this.placesValue.length) { overlay.addTo(this.map); }
    return overlay;
  }

  async loadOverlay(overlay) {
    try {
      const response = await fetch(this.overlayValue.url);
      if (!response.ok) { throw new Error(`${response.status} ${response.statusText}`); }

      overlay.addData(await response.json());
    } catch (error) {
      console.error('Failed to load the additional layer of the map:', error);
      // Turning it off and on tries again
      overlay.once('add', () => this.loadOverlay(overlay));
    }
  }

  overlayStyle(properties) {
    return markerStyle(safeColor(properties?.['marker-color'], OVERLAY_COLOR));
  }

  // The full address of a link, null if it is none for the browser to open
  linkAddress(url) {
    try {
      const { href, protocol } = new URL(url, window.location.href);
      return ['http:', 'https:'].includes(protocol) ? href : null;
    } catch {
      return null;
    }
  }

  // An element, as Leaflet takes a string for HTML
  overlayLabel({ name, url }) {
    const address = url ? this.linkAddress(url) : null;
    const label = document.createElement(address ? 'a' : 'span');
    label.textContent = name;
    if (address) { label.href = address; }
    return label;
  }

  addPoint({ name, lat, lon, parking }) {
    const size = parking ? 22 : 20;
    const icon = L.divIcon({
      className: parking ? 'gps-map-parking' : 'gps-map-point',
      iconSize: [size, size],
      html: parking ? 'P' : '',
    });
    const marker = L.marker([lat, lon], { icon, interactive: false, keyboard: false }).addTo(this.map);
    if (!name) { return; }

    // An element, as Leaflet takes a string for HTML
    const label = document.createElement('span');
    label.textContent = name;
    marker.bindTooltip(label, { permanent: true, direction: 'right', offset: [12, 0], className: 'gps-map-label' });
  }

  activate(active) {
    this.map.scrollWheelZoom[active ? 'enable' : 'disable']();
    if (L.Browser.mobile) { this.map.dragging[active ? 'enable' : 'disable'](); }
  }
}

function safeColor(color, fallback) {
  return /^#(?:[0-9a-f]{3}){1,2}$/i.test(color) ? color : fallback;
}

// Too light for a white rim, e.g. a pale color of a tag. Luminance and contrast
// as defined by WCAG.
function isLight(color) {
  const digits = color.slice(1);
  const size = digits.length / 3;
  const [red, green, blue] = [0, 1, 2].map((index) => {
    const part = digits.slice(index * size, (index + 1) * size);
    const value = parseInt(size === 1 ? part + part : part, 16) / 255;
    return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
  });
  const luminance = (0.2126 * red) + (0.7152 * green) + (0.0722 * blue);
  return 1.05 / (luminance + 0.05) < MIN_RIM_CONTRAST;
}

function markerStyle(color) {
  return { radius: 6, weight: 2, color: isLight(color) ? DARK_RIM : RIM, opacity: 1, fillColor: color, fillOpacity: 1 };
}

// Leaflet opens the tooltip on a click and a tap too, on top of the popup that
// has the same name
function popupReplacesTooltip(layer) {
  return layer
    .on('popupopen', () => layer.closeTooltip())
    .on('tooltipopen', () => { if (layer.isPopupOpen()) { layer.closeTooltip(); } });
}

// HTML, as the switch of Leaflet takes it
function groupLabel(name, color) {
  const className = isLight(color) ? 'gps-map-swatch gps-map-swatch-light' : 'gps-map-swatch';
  return `<span class="${className}" style="background-color: ${color}"></span> ${escapeHtml(name)}`;
}

if (typeof window !== 'undefined' && window.Stimulus) {
  window.Stimulus.register('gps-map', GpsMapController);
}

export default GpsMapController;
