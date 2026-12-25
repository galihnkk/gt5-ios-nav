import brightness from '@system.brightness';
import vibrator from '@system.vibrator';
import sensor from '@system.sensor';
import file from '@system.file';
import app from '@system.app';
import bridge from '../../common/bridge.js';
import {
  CMD,
  DEFAULT_ZOOM,
  MIN_ZOOM,
  MAX_ZOOM,
  KEEP_AWAKE_INTERVAL_MS,
  SCREEN_SIZE
} from '../../common/constants.js';
import {
  formatDistance,
  formatEta,
  formatDuration,
  formatManeuverLabel,
  headingToCardinal,
  pressureToAltitudeMeters,
  truncateText,
  evaluateHapticAlert,
  normalizeNavState
} from '../../common/navUtils.js';
import {
  drawManeuverArrow,
  drawSpeedSign,
  drawFallbackRoute,
  drawCompassDial
} from '../../common/arrowDrawer.js';

export default {
  data: {
    pageIndex: 0,
    darkMode: true,
    muted: false,
    active: false,
    rerouting: false,
    connected: false,
    hasRealMap: false,
    mapImageUri: '',
    prevMapUri: '',

    // Page 1 bindings
    distTurnText: 'Siap',
    streetText: 'Buka GT5 Nav di iPhone',
    etaText: '--',
    totalDistText: '--',
    speedText: '0 km/j',
    speedLimit: 0,
    speedLimitText: '',
    overspeed: false,
    statusText: 'Menghubungkan...',
    weatherText: '',
    rainAlert: false,

    // Page 2 bindings
    maneuverLabel: 'NAVIGASI SIAP',
    laneHint: '',
    nextTurnText: '',
    compassText: '--',
    altitudeText: '-- m',
    slopeText: '0%',
    tempText: '--°C',
    rainProbText: 'Cuaca',

    // Page 3 bindings
    tripDistText: '0.0 km',
    durationText: '00:00',
    avgSpeedText: '0 km/j',
    maxSpeedText: '0',
    heartRate: 0,
    hrText: '--',
    climbText: '0 m',
    themeBtnText: 'Terang',
    muteBtnText: 'Suara',
    stopBtnText: 'SOS',

    // Internal state
    zoom: DEFAULT_ZOOM,
    nav: null,
    sensorHeading: null,
    baroAltitude: null,
    alertState: {
      lastStepAlert: '',
      lastOverspeedMs: 0,
      lastRainMs: 0,
      lastRerouteFlag: false
    },
    keepAwakeTimer: null,
    pollTimer: null,
    hrSendCounter: 0
  },

  onInit() {
    this.nav = normalizeNavState({}, null);
    this.initBridge();
    this.startKeepAwake();
    this.subscribeSensors();
  },

  onReady() {
    this.redrawAllCanvases();
  },

  onShow() {
    this.keepScreenOn();
    this.redrawAllCanvases();
  },

  onDestroy() {
    if (this.keepAwakeTimer) {
      clearInterval(this.keepAwakeTimer);
      this.keepAwakeTimer = null;
    }
    if (this.pollTimer) {
      clearInterval(this.pollTimer);
      this.pollTimer = null;
    }
    this.unsubscribeSensors();
    bridge.dispose();
    this.cleanupMapFile(this.mapImageUri);
    this.cleanupMapFile(this.prevMapUri);
    try {
      brightness.setKeepScreenOn({ keepScreenOn: false });
    } catch (e) {}
  },

  initBridge() {
    const self = this;
    bridge.init({
      onStatus: function (status) {
        if (status === 'registered') {
          self.statusText = 'Menunggu iPhone...';
          self.requestNavSync();
        } else if (status === 'register_failed' || status === 'sdk_unavailable') {
          self.statusText = 'Mode Offline / Sim';
        }
      },
      onMessage: function (payload) {
        self.handlePhoneMessage(payload);
      },
      onFile: function (fileUri) {
        self.handleMapFile(fileUri);
      }
    });

    // Periodic lightweight sync heartbeat (2s when active, 5s when idle)
    this.pollTimer = setInterval(function () {
      self.requestNavSync();
      if (self.heartRate > 0) {
        self.hrSendCounter++;
        if (self.hrSendCounter >= 3) {
          self.hrSendCounter = 0;
          bridge.sendCommand(CMD.TELEMETRY, {
            hr: self.heartRate,
            alt: self.baroAltitude
          });
        }
      }
    }, 2500);
  },

  requestNavSync() {
    bridge.sendCommand(CMD.GET_NAV, {
      zoom: this.zoom,
      mapSeq: this.nav ? this.nav.mapSeq : 0
    });
  },

  handlePhoneMessage(payload) {
    if (!payload) return;
    if (payload.type === 'map_uri' && payload.uri) {
      this.handleMapFile(payload.uri);
      return;
    }

    const next = normalizeNavState(payload, this.nav);
    const prevSignKey = this.speedLimit + '_' + (this.overspeed ? '1' : '0');
    this.nav = next;
    this.connected = true;
    this.active = next.active;
    this.rerouting = next.rerouting;
    this.darkMode = next.darkMode;
    this.muted = next.muted;
    this.zoom = next.zoom;
    this.overspeed = Boolean(next.overspeed && next.speedLimit > 0);
    this.speedLimit = next.speedLimit;
    this.speedLimitText = next.speedLimit > 0 ? String(next.speedLimit) : '';
    this.rainAlert = next.rainAlert;

    this.themeBtnText = this.darkMode ? 'Terang' : 'Gelap';
    this.muteBtnText = this.muted ? 'Bisu' : 'Suara';
    this.stopBtnText = this.active ? 'Stop' : 'SOS';

    // Weather pill
    if (next.tempC !== null) {
      this.weatherText = next.rainProb >= 40
        ? (next.tempC + '°C • Hujan ' + next.rainProb + '%')
        : (next.tempC + '°C');
      this.tempText = next.tempC + '°C';
      this.rainProbText = 'Hujan ' + next.rainProb + '%';
    } else {
      this.weatherText = '';
      this.tempText = '--°C';
      this.rainProbText = 'Cuaca';
    }

    if (!next.active) {
      this.distTurnText = 'Siap';
      this.streetText = next.destination ? truncateText(next.destination, 24) : 'Pilih tujuan di iPhone';
      this.etaText = '--';
      this.totalDistText = '--';
      this.speedText = next.speedKmh + ' km/j';
      this.statusText = next.vehicle + ' • Terhubung';
      this.maneuverLabel = 'NAVIGASI SIAP';
      this.laneHint = '';
      this.nextTurnText = '';
    } else {
      this.distTurnText = formatDistance(next.distanceToTurn);
      this.streetText = truncateText(next.nextStreet || next.streetName || 'Ikuti rute', 26);
      this.etaText = formatEta(next.etaSeconds);
      this.totalDistText = formatDistance(next.totalDistance);
      this.speedText = next.speedKmh + ' km/j';

      const arrPart = next.arrivalTime ? ('Tiba ' + next.arrivalTime) : 'Aktif';
      const wpPart = next.waypointsLeft > 0 ? (' • ' + next.waypointsLeft + ' stop') : '';
      this.statusText = next.vehicle + ' • ' + arrPart + wpPart;

      this.maneuverLabel = formatManeuverLabel(next.maneuver).toUpperCase();
      this.laneHint = next.laneHint || '';
      if (next.nextManeuver && next.nextManeuver !== '') {
        this.nextTurnText = 'Lalu: ' + formatManeuverLabel(next.nextManeuver) +
          (next.nextManeuverDist > 0 ? (' (' + formatDistance(next.nextManeuverDist) + ')') : '');
      } else {
        this.nextTurnText = '';
      }
    }

    // Compass & elevation
    const hdg = this.sensorHeading !== null ? this.sensorHeading : next.heading;
    this.compassText = headingToCardinal(hdg) + ' ' + Math.round(((hdg % 360) + 360) % 360) + '°';

    const alt = next.altitude !== null ? next.altitude : this.baroAltitude;
    this.altitudeText = alt !== null ? (alt + ' m') : '-- m';
    this.slopeText = (next.slopePct >= 0 ? '+' : '') + next.slopePct.toFixed(0) + '%';

    // Trip stats
    this.tripDistText = (next.tripDistance / 1000).toFixed(1) + ' km';
    this.durationText = formatDuration(next.elapsedSeconds);
    this.avgSpeedText = next.avgSpeedKmh + ' km/j';
    this.maxSpeedText = next.maxSpeedKmh + '';
    this.climbText = next.totalClimb + ' m';

    // Haptic alerts
    const alertType = evaluateHapticAlert(next, this.alertState, Date.now());
    this.triggerHaptic(alertType);

    // Canvas updates
    const newSignKey = this.speedLimit + '_' + (this.overspeed ? '1' : '0');
    this.drawPageCanvases(prevSignKey !== newSignKey);
  },

  handleMapFile(fileUri) {
    if (!fileUri) return;
    const lower = String(fileUri).toLowerCase();
    // Ignore non-image text files
    if (lower.endsWith('.txt') || lower.endsWith('.json')) {
      this.readJsonFile(fileUri);
      return;
    }

    // Double-buffer swap so previous image stays visible until new PNG loads
    const oldUri = this.prevMapUri;
    this.prevMapUri = this.mapImageUri;
    this.mapImageUri = fileUri;
    this.hasRealMap = true;

    if (oldUri && oldUri !== fileUri && oldUri !== this.prevMapUri) {
      this.cleanupMapFile(oldUri);
    }
  },

  readJsonFile(uri) {
    const self = this;
    try {
      file.readText({
        uri: uri,
        success: function (res) {
          if (res && res.text) {
            try {
              const obj = JSON.parse(res.text);
              self.handlePhoneMessage(obj);
            } catch (e) {}
          }
        },
        fail: function () {}
      });
    } catch (e) {}
  },

  cleanupMapFile(uri) {
    if (!uri) return;
    try {
      file.delete({ uri: uri, success: function () {}, fail: function () {} });
    } catch (e) {}
  },

  redrawAllCanvases() {
    this.drawPageCanvases(true);
  },

  drawPageCanvases(forceSign) {
    const n = this.nav || normalizeNavState({}, null);
    const arrowColor = this.overspeed ? '#FF3B30' : (this.darkMode ? '#00FF88' : '#00A152');
    const warnColor = this.darkMode ? '#FFC107' : '#E68A00';

    if (this.pageIndex === 0) {
      const arrowEl = this.$refs.arrowCanvas;
      if (arrowEl) {
        const actx = arrowEl.getContext('2d');
        drawManeuverArrow(actx, 54, n.active ? n.maneuver : 'idle', arrowColor, warnColor);
      }
      if (!this.hasRealMap) {
        const fbEl = this.$refs.fallbackCanvas;
        if (fbEl) {
          const fctx = fbEl.getContext('2d');
          drawFallbackRoute(fctx, SCREEN_SIZE, SCREEN_SIZE, n.routePoints, this.darkMode);
        }
      }
      if (forceSign || this.speedLimit > 0) {
        const signEl = this.$refs.speedSignCanvas;
        if (signEl) {
          const sctx = signEl.getContext('2d');
          drawSpeedSign(sctx, 58, this.speedLimit, this.overspeed);
        }
      }
    } else if (this.pageIndex === 1) {
      const arrowLgEl = this.$refs.arrowLgCanvas;
      if (arrowLgEl) {
        const lctx = arrowLgEl.getContext('2d');
        drawManeuverArrow(lctx, 96, n.active ? n.maneuver : 'idle', arrowColor, warnColor);
      }
      const compEl = this.$refs.compassCanvas;
      if (compEl) {
        const cctx = compEl.getContext('2d');
        const hdg = this.sensorHeading !== null ? this.sensorHeading : n.heading;
        drawCompassDial(cctx, 122, hdg, this.darkMode);
      }
    }
  },

  onPageChange(e) {
    this.pageIndex = e && typeof e.index === 'number' ? e.index : 0;
    this.redrawAllCanvases();
  },

  onRootSwipe(e) {
    // Allow exiting app only when swiping right on the first page
    if (e && e.direction === 'right' && this.pageIndex === 0) {
      app.terminate();
    }
  },

  onZoomIn() {
    if (this.zoom < MAX_ZOOM) {
      this.zoom++;
      this.statusText = 'Zoom ' + this.zoom + 'x';
      bridge.sendCommand(CMD.SET_ZOOM, { zoom: this.zoom });
      this.vibrateShort();
    }
  },

  onZoomOut() {
    if (this.zoom > MIN_ZOOM) {
      this.zoom--;
      this.statusText = 'Zoom ' + this.zoom + 'x';
      bridge.sendCommand(CMD.SET_ZOOM, { zoom: this.zoom });
      this.vibrateShort();
    }
  },

  onQuickHome() {
    this.vibrateShort();
    this.statusText = 'Rute ke Rumah...';
    this.pageIndex = 0;
    bridge.sendCommand(CMD.START_HOME, {});
  },

  onQuickWork() {
    this.vibrateShort();
    this.statusText = 'Rute ke Kantor...';
    this.pageIndex = 0;
    bridge.sendCommand(CMD.START_WORK, {});
  },

  onQuickReroute() {
    this.vibrateShort();
    this.rerouting = true;
    this.pageIndex = 0;
    bridge.sendCommand(CMD.REROUTE, {});
  },

  onToggleTheme() {
    this.darkMode = !this.darkMode;
    this.themeBtnText = this.darkMode ? 'Terang' : 'Gelap';
    this.vibrateShort();
    bridge.sendCommand(CMD.TOGGLE_THEME, { darkMode: this.darkMode });
    this.redrawAllCanvases();
  },

  onToggleMute() {
    this.muted = !this.muted;
    this.muteBtnText = this.muted ? 'Bisu' : 'Suara';
    this.vibrateShort();
    bridge.sendCommand(CMD.TOGGLE_MUTE, { muted: this.muted });
  },

  onStopOrSos() {
    this.vibrateDouble();
    if (this.active) {
      bridge.sendCommand(CMD.STOP_NAV, {});
      this.statusText = 'Navigasi dihentikan';
    } else {
      bridge.sendCommand(CMD.SOS, {});
      this.statusText = 'Sinyal SOS dikirim!';
    }
  },

  // ==================== SENSORS & KEEP AWAKE ====================
  startKeepAwake() {
    this.keepScreenOn();
    const self = this;
    this.keepAwakeTimer = setInterval(function () {
      if (self.active) {
        self.keepScreenOn();
      }
    }, KEEP_AWAKE_INTERVAL_MS);
  },

  keepScreenOn() {
    try {
      brightness.setKeepScreenOn({ keepScreenOn: true });
    } catch (e) {}
  },

  subscribeSensors() {
    const self = this;
    try {
      sensor.subscribeCompass({
        success: function (res) {
          if (res && typeof res.direction === 'number') {
            self.sensorHeading = res.direction;
          }
        },
        fail: function () {}
      });
    } catch (e) {}

    try {
      sensor.subscribeBarometer({
        success: function (res) {
          if (res && typeof res.pressure === 'number') {
            const alt = pressureToAltitudeMeters(res.pressure / 100);
            if (alt !== null) {
              self.baroAltitude = alt;
            }
          }
        },
        fail: function () {}
      });
    } catch (e) {}

    try {
      sensor.subscribeHeartRate({
        success: function (res) {
          if (res && typeof res.heartRate === 'number' && res.heartRate > 0) {
            self.heartRate = Math.round(res.heartRate);
            self.hrText = String(self.heartRate);
          }
        },
        fail: function () {}
      });
    } catch (e) {}
  },

  unsubscribeSensors() {
    try { sensor.unsubscribeCompass(); } catch (e) {}
    try { sensor.unsubscribeBarometer(); } catch (e) {}
    try { sensor.unsubscribeHeartRate(); } catch (e) {}
  },

  // ==================== SMART HAPTICS ====================
  vibrateShort() {
    try {
      vibrator.vibrate({ mode: 'short' });
    } catch (e) {}
  },

  vibrateLong() {
    try {
      vibrator.vibrate({ mode: 'long' });
    } catch (e) {}
  },

  vibrateDouble() {
    const self = this;
    this.vibrateShort();
    setTimeout(function () {
      self.vibrateShort();
    }, 320);
  },

  vibrateTriple() {
    const self = this;
    this.vibrateShort();
    setTimeout(function () {
      self.vibrateShort();
      setTimeout(function () {
        self.vibrateLong();
      }, 280);
    }, 280);
  },

  triggerHaptic(type) {
    if (type === 'none') return;
    if (type === 'turn_far') this.vibrateShort();
    else if (type === 'turn_near') this.vibrateDouble();
    else if (type === 'turn_now') this.vibrateLong();
    else if (type === 'overspeed') this.vibrateDouble();
    else if (type === 'arrive') this.vibrateTriple();
    else if (type === 'reroute') this.vibrateLong();
    else if (type === 'rain') this.vibrateShort();
  }
};
