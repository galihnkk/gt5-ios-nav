/**
 * Pure utility functions for GT5 Nav Pro (JerryScript / QuickJS ES6-safe)
 * No optional chaining or nullish coalescing for maximum Lite Wearable compatibility.
 */

export function formatDistance(meters) {
  if (meters === null || meters === undefined || isNaN(meters) || meters < 0) {
    return '--';
  }
  if (meters >= 1000) {
    return (meters / 1000).toFixed(meters >= 10000 ? 0 : 1) + ' km';
  }
  if (meters >= 100) {
    return (Math.round(meters / 10) * 10) + ' m';
  }
  return Math.round(meters) + ' m';
}

export function formatEta(seconds) {
  if (seconds === null || seconds === undefined || isNaN(seconds) || seconds <= 0) {
    return '--';
  }
  const mins = Math.max(1, Math.round(seconds / 60));
  if (mins >= 60) {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    return m > 0 ? (h + 'j ' + m + 'm') : (h + 'j');
  }
  return mins + ' mnt';
}

export function formatDuration(seconds) {
  if (seconds === null || seconds === undefined || isNaN(seconds) || seconds < 0) {
    return '00:00';
  }
  const s = Math.floor(seconds);
  const h = Math.floor(s / 3600);
  const m = Math.floor((s % 3600) / 60);
  const sec = s % 60;
  const mm = m < 10 ? ('0' + m) : String(m);
  const ss = sec < 10 ? ('0' + sec) : String(sec);
  if (h > 0) {
    return h + ':' + mm + ':' + ss;
  }
  return mm + ':' + ss;
}

export function formatManeuverLabel(maneuver) {
  switch (maneuver) {
    case 'turn-left': return 'Belok Kiri';
    case 'turn-right': return 'Belok Kanan';
    case 'sharp-left': return 'Tajam Kiri';
    case 'sharp-right': return 'Tajam Kanan';
    case 'slight-left': return 'Serong Kiri';
    case 'slight-right': return 'Serong Kanan';
    case 'uturn': return 'Putar Balik';
    case 'roundabout': return 'Bundaran';
    case 'keep-left': return 'Tetap Kiri';
    case 'keep-right': return 'Tetap Kanan';
    case 'arrive': return 'Tiba Tujuan';
    case 'ferry': return 'Naik Feri';
    case 'idle': return 'Siap';
    default: return 'Lurus Terus';
  }
}

export function headingToCardinal(deg) {
  if (deg === null || deg === undefined || isNaN(deg)) {
    return '--';
  }
  const normalized = ((deg % 360) + 360) % 360;
  const dirs = ['U', 'TL', 'T', 'TG', 'S', 'BD', 'B', 'BL'];
  const idx = Math.round(normalized / 45) % 8;
  return dirs[idx];
}

export function pressureToAltitudeMeters(hPa) {
  if (!hPa || isNaN(hPa) || hPa <= 0) {
    return null;
  }
  return Math.round(44330 * (1 - Math.pow(hPa / 1013.25, 0.1903)));
}

export function truncateText(str, maxLen) {
  if (!str) return '';
  const s = String(str);
  if (s.length <= maxLen) return s;
  return s.slice(0, Math.max(1, maxLen - 1)) + '…';
}

export function parseNavPayload(raw) {
  if (!raw) return null;
  if (typeof raw === 'object') return raw;
  if (typeof raw === 'string') {
    try {
      return JSON.parse(raw);
    } catch (e) {
      return null;
    }
  }
  return null;
}

export function buildCommandJson(cmd, extra) {
  const payload = {
    v: 2,
    cmd: cmd,
    ts: Date.now()
  };
  if (extra && typeof extra === 'object') {
    const keys = Object.keys(extra);
    for (let i = 0; i < keys.length; i++) {
      const k = keys[i];
      payload[k] = extra[k];
    }
  }
  return JSON.stringify(payload);
}

/**
 * Evaluates which haptic pattern to fire for upcoming maneuvers and overspeed.
 * Returns: 'none' | 'turn_far' | 'turn_near' | 'turn_now' | 'arrive' | 'overspeed' | 'reroute' | 'rain'
 */
export function evaluateHapticAlert(nav, alertState, nowMs) {
  if (!nav || !alertState) return 'none';

  if (nav.rerouting) {
    if (!alertState.lastRerouteFlag) {
      alertState.lastRerouteFlag = true;
      return 'reroute';
    }
  } else {
    alertState.lastRerouteFlag = false;
  }

  if (nav.overspeed && nav.speedLimit > 0) {
    if (nowMs - (alertState.lastOverspeedMs || 0) > 15000) {
      alertState.lastOverspeedMs = nowMs;
      return 'overspeed';
    }
  }

  if (nav.rainAlert && (nav.rainProb || 0) >= 60) {
    if (nowMs - (alertState.lastRainMs || 0) > 300000) {
      alertState.lastRainMs = nowMs;
      return 'rain';
    }
  }

  if (!nav.active) return 'none';

  const d = typeof nav.distanceToTurn === 'number' ? nav.distanceToTurn : 9999;
  const maneuver = nav.maneuver || 'straight';
  const street = nav.nextStreet || nav.streetName || '';
  const stepKey = maneuver + '|' + street;

  if (maneuver === 'arrive' && d <= 35) {
    if (alertState.lastStepAlert !== stepKey + '|arrive') {
      alertState.lastStepAlert = stepKey + '|arrive';
      return 'arrive';
    }
    return 'none';
  }

  if (d <= 30 && alertState.lastStepAlert !== stepKey + '|30') {
    alertState.lastStepAlert = stepKey + '|30';
    return 'turn_now';
  }
  if (d > 30 && d <= 100 &&
      alertState.lastStepAlert !== stepKey + '|100' &&
      alertState.lastStepAlert !== stepKey + '|30') {
    alertState.lastStepAlert = stepKey + '|100';
    return 'turn_near';
  }
  if (d > 100 && d <= 250 &&
      alertState.lastStepAlert !== stepKey + '|250' &&
      alertState.lastStepAlert !== stepKey + '|100' &&
      alertState.lastStepAlert !== stepKey + '|30') {
    alertState.lastStepAlert = stepKey + '|250';
    return 'turn_far';
  }

  return 'none';
}

export function normalizeNavState(raw, prev) {
  const base = prev || {};
  return {
    active: Boolean(raw.active),
    rerouting: Boolean(raw.rerouting),
    maneuver: raw.maneuver || 'idle',
    nextManeuver: raw.nextManeuver || '',
    nextManeuverDist: typeof raw.nextManeuverDist === 'number' ? raw.nextManeuverDist : 0,
    distanceToTurn: typeof raw.distanceToTurn === 'number' ? raw.distanceToTurn : 0,
    totalDistance: typeof raw.totalDistance === 'number' ? raw.totalDistance : 0,
    tripDistance: typeof raw.tripDistance === 'number' ? raw.tripDistance : (base.tripDistance || 0),
    etaSeconds: typeof raw.etaSeconds === 'number' ? raw.etaSeconds : 0,
    elapsedSeconds: typeof raw.elapsedSeconds === 'number' ? raw.elapsedSeconds : 0,
    arrivalTime: raw.arrivalTime || '',
    speedKmh: typeof raw.speedKmh === 'number' ? Math.round(raw.speedKmh) : 0,
    avgSpeedKmh: typeof raw.avgSpeedKmh === 'number' ? Math.round(raw.avgSpeedKmh) : 0,
    maxSpeedKmh: typeof raw.maxSpeedKmh === 'number' ? Math.round(raw.maxSpeedKmh) : 0,
    speedLimit: typeof raw.speedLimit === 'number' ? raw.speedLimit : 0,
    overspeed: Boolean(raw.overspeed),
    streetName: raw.streetName || '',
    nextStreet: raw.nextStreet || '',
    destination: raw.destination || '',
    vehicle: raw.vehicle || 'Motor',
    laneHint: raw.laneHint || '',
    heading: typeof raw.heading === 'number' ? raw.heading : 0,
    altitude: typeof raw.altitude === 'number' ? Math.round(raw.altitude) : null,
    slopePct: typeof raw.slopePct === 'number' ? raw.slopePct : 0,
    totalClimb: typeof raw.totalClimb === 'number' ? Math.round(raw.totalClimb) : 0,
    tempC: typeof raw.tempC === 'number' ? Math.round(raw.tempC) : null,
    rainProb: typeof raw.rainProb === 'number' ? Math.round(raw.rainProb) : 0,
    rainAlert: Boolean(raw.rainAlert),
    weatherCode: typeof raw.weatherCode === 'number' ? raw.weatherCode : 0,
    darkMode: typeof raw.darkMode === 'boolean' ? raw.darkMode : (base.darkMode !== false),
    muted: Boolean(raw.muted),
    zoom: typeof raw.zoom === 'number' ? raw.zoom : (base.zoom || 16),
    mapSeq: typeof raw.mapSeq === 'number' ? raw.mapSeq : 0,
    waypointsLeft: typeof raw.waypointsLeft === 'number' ? raw.waypointsLeft : 0,
    routePoints: Array.isArray(raw.routePoints) ? raw.routePoints : []
  };
}
