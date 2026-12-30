/* global L */
import { Controller } from '@hotwired/stimulus';

const OVERLAY_COLOR = '#495057';

// Map of the gps macro. Leaflet is only loaded on pages with such a map.
class GpsMapController extends Controller {
  static values = {
    points: Array,
    layers: Array,
    overlay: Object,
    zoomIn: String,
    zoomOut: String,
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
      this.map.invalidateSize();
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
    });
    L.control.zoom({ zoomInTitle: this.zoomInValue, zoomOutTitle: this.zoomOutValue }).addTo(this.map);
    L.control.scale({ imperial: false }).addTo(this.map);
    this.addLayers();
    this.pointsValue.forEach(point => this.addPoint(point));
    this.map.fitBounds(this.pointsValue.map(({ lat, lon }) => [lat, lon]), { padding: [45, 45], maxZoom: 16 });

    this.map.on('click', () => this.activate(true));
    this.map.on('mouseout', () => this.activate(false));
    // A finger never leaves the map, it taps next to it
    this.onPageClick = (event) => { if (!this.element.contains(event.target)) { this.activate(false); } };
    document.addEventListener('click', this.onPageClick);
  }

  addLayers() {
    const layers = this.layersValue.map(({ name, url, ...options }) => ({ name, layer: L.tileLayer(url, options) }));
    layers[0]?.layer.addTo(this.map);
    const overlay = this.overlayValue.url ? this.addOverlay() : null;
    if (layers.length < 2 && !overlay) { return; }

    // Added one by one, as two maps may have the same name. The switch of
    // Leaflet takes the names for HTML.
    const control = L.control.layers();
    layers.forEach(({ name, layer }) => control.addBaseLayer(layer, escapeHtml(name)));
    if (overlay) { control.addOverlay(overlay, escapeHtml(this.overlayValue.name)); }
    control.addTo(this.map);
  }

  // More places from a GeoJSON file, with the properties name, url and
  // marker-color (simplestyle). Their names only show up on demand, as the map
  // below often has the same name already.
  addOverlay() {
    const overlay = L.geoJSON(null, {
      pointToLayer: (feature, position) => L.circleMarker(position),
      style: ({ properties }) => this.overlayStyle(properties),
      onEachFeature: ({ properties }, layer) => {
        if (!properties?.name) { return; }

        layer.bindTooltip(this.overlayLabel({ name: properties.name })).bindPopup(this.overlayLabel(properties));
      },
    }).addTo(this.map);
    this.loadOverlay(overlay);
    return overlay;
  }

  async loadOverlay(overlay) {
    try {
      const response = await fetch(this.overlayValue.url);
      if (!response.ok) { throw new Error(`${response.status} ${response.statusText}`); }

      overlay.addData(await response.json());
    } catch (error) {
      console.error('Failed to load the additional layer of the map:', error);
    }
  }

  overlayStyle(properties) {
    const color = properties?.['marker-color'];
    return {
      radius: 6,
      weight: 2,
      color: '#fff',
      opacity: 1,
      fillColor: /^#(?:[0-9a-f]{3}){1,2}$/i.test(color) ? color : OVERLAY_COLOR,
      fillOpacity: 1,
    };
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

if (typeof window !== 'undefined' && window.Stimulus) {
  window.Stimulus.register('gps-map', GpsMapController);
}

export default GpsMapController;
