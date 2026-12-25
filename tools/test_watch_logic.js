import assert from 'assert';
import {
  formatDistance,
  formatEta,
  formatDuration,
  formatManeuverLabel,
  headingToCardinal,
  pressureToAltitudeMeters,
  buildCommandJson,
  parseNavPayload,
  evaluateHapticAlert,
  normalizeNavState
} from '../watch-gt5/entry/src/main/js/MainAbility/common/navUtils.js';

// Formatting tests
assert.strictEqual(formatDistance(0), '0 m');
assert.strictEqual(formatDistance(84), '84 m');
assert.strictEqual(formatDistance(247), '250 m');
assert.strictEqual(formatDistance(1460), '1.5 km');
assert.strictEqual(formatDistance(12400), '12 km');
assert.strictEqual(formatDistance(null), '--');

assert.strictEqual(formatEta(0), '--');
assert.strictEqual(formatEta(55), '1 mnt');
assert.strictEqual(formatEta(3600), '1j');
assert.strictEqual(formatEta(4500), '1j 15m');

assert.strictEqual(formatDuration(65), '01:05');
assert.strictEqual(formatDuration(3665), '1:01:05');

assert.strictEqual(formatManeuverLabel('turn-right'), 'Belok Kanan');
assert.strictEqual(formatManeuverLabel('roundabout'), 'Bundaran');
assert.strictEqual(formatManeuverLabel('arrive'), 'Tiba Tujuan');

assert.strictEqual(headingToCardinal(0), 'U');
assert.strictEqual(headingToCardinal(90), 'T');
assert.strictEqual(headingToCardinal(180), 'S');
assert.strictEqual(headingToCardinal(270), 'B');
assert.strictEqual(headingToCardinal(405), 'TL');

// Barometer altitude check
assert.strictEqual(pressureToAltitudeMeters(1013.25), 0);
assert.ok(pressureToAltitudeMeters(950) > 500 && pressureToAltitudeMeters(950) < 600);

// Command JSON roundtrip
const cmdStr = buildCommandJson('SET_ZOOM', { zoom: 17 });
const parsed = parseNavPayload(cmdStr);
assert.strictEqual(parsed.v, 2);
assert.strictEqual(parsed.cmd, 'SET_ZOOM');
assert.strictEqual(parsed.zoom, 17);
assert.ok(parsed.ts > 0);

// Haptic alert state machine
const state = { lastStepAlert: '', lastOverspeedMs: 0, lastRainMs: 0, lastRerouteFlag: false };
const baseNav = normalizeNavState({ active: true, maneuver: 'turn-left', nextStreet: 'Jl. Sudirman', distanceToTurn: 210 }, null);
assert.strictEqual(evaluateHapticAlert(baseNav, state, 1000), 'turn_far');
assert.strictEqual(evaluateHapticAlert(baseNav, state, 2000), 'none'); // no spam
assert.strictEqual(evaluateHapticAlert({ ...baseNav, distanceToTurn: 80 }, state, 3000), 'turn_near');
assert.strictEqual(evaluateHapticAlert({ ...baseNav, distanceToTurn: 20 }, state, 4000), 'turn_now');
assert.strictEqual(evaluateHapticAlert({ ...baseNav, overspeed: true, speedLimit: 50 }, state, 20000), 'overspeed');
assert.strictEqual(evaluateHapticAlert({ ...baseNav, overspeed: true, speedLimit: 50 }, state, 25000), 'none'); // cooldown
assert.strictEqual(evaluateHapticAlert({ ...baseNav, maneuver: 'arrive', distanceToTurn: 25 }, state, 30000), 'arrive');
assert.strictEqual(evaluateHapticAlert({ ...baseNav, rerouting: true }, state, 31000), 'reroute');
assert.strictEqual(evaluateHapticAlert({ ...baseNav, rainAlert: true, rainProb: 80 }, state, 400000), 'rain');

console.log('ALL WATCH GT 5 JS UNIT TESTS PASSED!');
