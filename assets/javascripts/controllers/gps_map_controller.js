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
  }

  addLayers() {
    // The switch of Leaflet takes the names for HTML
    const layers = this.layersValue.map(({ name, url, ...options }) => [escapeHtml(name), L.tileLayer(url, options)]);
    layers[0]?.[1].addTo(this.map);
    const overlays = this.overlayValue.url ? { [escapeHtml(this.overlayValue.name)]: this.addOverlay() } : {};
    if (layers.length > 1 || this.overlayValue.url) {
      L.control.layers(Object.fromEntries(layers), overlays).addTo(this.map);
    }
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

  // An element, as Leaflet takes a string for HTML
  overlayLabel({ name, url }) {
    const target = url ? URL.parse(url, window.location.href) : null;
    const label = document.createElement(['http:', 'https:'].includes(target?.protocol) ? 'a' : 'span');
    label.textContent = name;
    if (label.matches('a')) { label.href = target.href; }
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
    if (active) { this.map.dragging.enable(); }
  }
}

if (typeof window !== 'undefined' && window.Stimulus) {
  window.Stimulus.register('gps-map', GpsMapController);
}

export default GpsMapController;
