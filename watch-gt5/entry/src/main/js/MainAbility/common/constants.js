/**
 * GT5 Nav Pro - Shared constants for Huawei Watch GT 5 (HarmonyOS 5.0 Lite Wearable, 466x466)
 *
 * Replace PHONE_APP_PACKAGE_NAME and PHONE_APP_FINGERPRINT with your own iOS bundle ID
 * and Huawei AppGallery Connect / Wear Engine certificate fingerprint before signing.
 */
export const PHONE_APP_PACKAGE_NAME = 'id.gt5nav.ios';
export const PHONE_APP_FINGERPRINT = 'REPLACE_WITH_PHONE_APP_FINGERPRINT';

export const SCREEN_SIZE = 466;
export const SCREEN_CENTER = 233;

export const MIN_ZOOM = 14;
export const MAX_ZOOM = 18;
export const DEFAULT_ZOOM = 16;

export const PROTOCOL_VERSION = 2;

export const CMD = {
  PING: 'PING',
  GET_NAV: 'GET_NAV',
  SET_ZOOM: 'SET_ZOOM',
  REROUTE: 'REROUTE',
  STOP_NAV: 'STOP_NAV',
  START_HOME: 'START_HOME',
  START_WORK: 'START_WORK',
  TOGGLE_THEME: 'TOGGLE_THEME',
  TOGGLE_MUTE: 'TOGGLE_MUTE',
  SOS: 'SOS',
  TELEMETRY: 'TELEMETRY'
};

export const THEME_DARK = {
  name: 'dark',
  bg: '#080D14',
  hudBg: '#0B121C',
  divider: '#1E344D',
  dividerAlert: '#FF3B30',
  textPrimary: '#FFFFFF',
  textSecondary: '#9FB3C8',
  textMuted: '#6E859E',
  accentCyan: '#00E5FF',
  accentGreen: '#00FF88',
  accentAmber: '#FFC107',
  accentRed: '#FF3B30',
  btnBg: '#121E2E'
};

export const THEME_LIGHT = {
  name: 'light',
  bg: '#E8EEF5',
  hudBg: '#FFFFFF',
  divider: '#C5D2E0',
  dividerAlert: '#D50000',
  textPrimary: '#0B121C',
  textSecondary: '#3E5266',
  textMuted: '#6B7E91',
  accentCyan: '#0077CC',
  accentGreen: '#00A152',
  accentAmber: '#E68A00',
  accentRed: '#D50000',
  btnBg: '#DCE5F0'
};

export const HAPTIC_COOLDOWN_MS = 15000;
export const KEEP_AWAKE_INTERVAL_MS = 20000;
export const MAP_REFRESH_THROTTLE_MS = 1200;
