/**
 * Crisp 2D Canvas Vector Renderers for HarmonyOS Lite Wearable <canvas> (466x466 Watch GT 5)
 * Uses standard HTML5 2D Canvas context methods supported by Huawei Lite Wearable.
 */

export function drawManeuverArrow(ctx, size, maneuver, color, accentColor) {
  if (!ctx) return;
  const s = size || 56;
  const k = s / 56;
  ctx.clearRect(0, 0, s, s);

  const main = color || '#00FF88';
  const warn = accentColor || '#FFC107';

  ctx.strokeStyle = main;
  ctx.fillStyle = main;
  ctx.lineWidth = Math.max(3, 5.5 * k);
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  if (maneuver === 'idle') {
    ctx.beginPath();
    ctx.arc(28 * k, 28 * k, 9 * k, 0, Math.PI * 2);
    ctx.fillStyle = '#00E5FF';
    ctx.fill();
    ctx.lineWidth = Math.max(2, 3 * k);
    ctx.strokeStyle = 'rgba(0,229,255,0.45)';
    ctx.beginPath();
    ctx.arc(28 * k, 28 * k, 16 * k, 0, Math.PI * 2);
    ctx.stroke();
    return;
  }

  if (maneuver === 'arrive') {
    ctx.strokeStyle = warn;
    ctx.beginPath();
    ctx.moveTo(16 * k, 47 * k);
    ctx.lineTo(16 * k, 10 * k);
    ctx.stroke();
    ctx.fillStyle = main;
    ctx.fillRect(18 * k, 10 * k, 26 * k, 18 * k);
    ctx.fillStyle = '#0B121C';
    ctx.fillRect(18 * k, 10 * k, 9 * k, 9 * k);
    ctx.fillRect(27 * k, 19 * k, 9 * k, 9 * k);
    ctx.fillRect(36 * k, 10 * k, 8 * k, 9 * k);
    return;
  }

  if (maneuver === 'turn-left' || maneuver === 'keep-left') {
    ctx.beginPath();
    ctx.moveTo(38 * k, 46 * k);
    ctx.lineTo(38 * k, 22 * k);
    ctx.lineTo(12 * k, 22 * k);
    ctx.stroke();
    drawHead(ctx, 12 * k, 22 * k, Math.PI, 11 * k, main);
    return;
  }

  if (maneuver === 'turn-right' || maneuver === 'keep-right') {
    ctx.beginPath();
    ctx.moveTo(18 * k, 46 * k);
    ctx.lineTo(18 * k, 22 * k);
    ctx.lineTo(44 * k, 22 * k);
    ctx.stroke();
    drawHead(ctx, 44 * k, 22 * k, 0, 11 * k, main);
    return;
  }

  if (maneuver === 'slight-left') {
    ctx.beginPath();
    ctx.moveTo(35 * k, 46 * k);
    ctx.lineTo(35 * k, 30 * k);
    ctx.lineTo(15 * k, 12 * k);
    ctx.stroke();
    drawHead(ctx, 15 * k, 12 * k, -Math.PI * 0.78, 11 * k, main);
    return;
  }

  if (maneuver === 'slight-right') {
    ctx.beginPath();
    ctx.moveTo(21 * k, 46 * k);
    ctx.lineTo(21 * k, 30 * k);
    ctx.lineTo(41 * k, 12 * k);
    ctx.stroke();
    drawHead(ctx, 41 * k, 12 * k, -Math.PI * 0.22, 11 * k, main);
    return;
  }

  if (maneuver === 'sharp-left') {
    ctx.beginPath();
    ctx.moveTo(38 * k, 46 * k);
    ctx.lineTo(38 * k, 16 * k);
    ctx.lineTo(14 * k, 38 * k);
    ctx.stroke();
    drawHead(ctx, 14 * k, 38 * k, Math.PI * 0.77, 11 * k, main);
    return;
  }

  if (maneuver === 'sharp-right') {
    ctx.beginPath();
    ctx.moveTo(18 * k, 46 * k);
    ctx.lineTo(18 * k, 16 * k);
    ctx.lineTo(42 * k, 38 * k);
    ctx.stroke();
    drawHead(ctx, 42 * k, 38 * k, Math.PI * 0.23, 11 * k, main);
    return;
  }

  if (maneuver === 'uturn') {
    ctx.beginPath();
    ctx.moveTo(38 * k, 45 * k);
    ctx.lineTo(38 * k, 20 * k);
    ctx.arc(28 * k, 20 * k, 10 * k, 0, Math.PI, true);
    ctx.lineTo(18 * k, 40 * k);
    ctx.stroke();
    drawHead(ctx, 18 * k, 42 * k, Math.PI * 0.5, 10 * k, main);
    return;
  }

  if (maneuver === 'roundabout') {
    ctx.beginPath();
    ctx.arc(28 * k, 28 * k, 12 * k, 0, Math.PI * 2);
    ctx.stroke();
    ctx.beginPath();
    ctx.moveTo(28 * k, 40 * k);
    ctx.lineTo(28 * k, 49 * k);
    ctx.moveTo(28 * k, 16 * k);
    ctx.lineTo(28 * k, 8 * k);
    ctx.stroke();
    drawHead(ctx, 28 * k, 7 * k, -Math.PI * 0.5, 9 * k, main);
    return;
  }

  // Straight / default
  ctx.beginPath();
  ctx.moveTo(28 * k, 47 * k);
  ctx.lineTo(28 * k, 11 * k);
  ctx.stroke();
  drawHead(ctx, 28 * k, 10 * k, -Math.PI * 0.5, 12 * k, main);
}

function drawHead(ctx, tipX, tipY, angleRad, len, color) {
  ctx.strokeStyle = color;
  ctx.beginPath();
  ctx.moveTo(tipX - len * Math.cos(angleRad - 0.65), tipY - len * Math.sin(angleRad - 0.65));
  ctx.lineTo(tipX, tipY);
  ctx.lineTo(tipX - len * Math.cos(angleRad + 0.65), tipY - len * Math.sin(angleRad + 0.65));
  ctx.stroke();
}

export function drawSpeedSign(ctx, size, limit, overspeed) {
  if (!ctx) return;
  const s = size || 58;
  ctx.clearRect(0, 0, s, s);
  if (!limit || limit <= 0) return;

  const r = s / 2;
  ctx.beginPath();
  ctx.arc(r, r, r - 2, 0, Math.PI * 2);
  ctx.fillStyle = overspeed ? '#FF1744' : '#E53935';
  ctx.fill();

  ctx.beginPath();
  ctx.arc(r, r, r - 7, 0, Math.PI * 2);
  ctx.fillStyle = overspeed ? '#FFEBEE' : '#FFFFFF';
  ctx.fill();
}

export function drawFallbackRoute(ctx, width, height, points, darkMode) {
  if (!ctx) return;
  ctx.clearRect(0, 0, width, height);

  ctx.fillStyle = darkMode ? '#080D14' : '#E8EEF5';
  ctx.fillRect(0, 0, width, height);

  // Subtle radar / grid rings
  const cx = width / 2;
  const cy = height * 0.58;
  ctx.strokeStyle = darkMode ? 'rgba(30, 52, 77, 0.55)' : 'rgba(130, 154, 177, 0.45)';
  ctx.lineWidth = 1.5;
  const radii = [60, 120, 180];
  for (let i = 0; i < radii.length; i++) {
    ctx.beginPath();
    ctx.arc(cx, cy, radii[i], 0, Math.PI * 2);
    ctx.stroke();
  }

  // Crosshair axes
  ctx.beginPath();
  ctx.moveTo(0, cy);
  ctx.lineTo(width, cy);
  ctx.moveTo(cx, 0);
  ctx.lineTo(cx, height);
  ctx.stroke();

  if (points && points.length >= 2) {
    // Route casing
    ctx.beginPath();
    ctx.strokeStyle = darkMode ? '#003B5C' : '#0B2545';
    ctx.lineWidth = 13;
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    for (let i = 0; i < points.length; i++) {
      const p = points[i];
      if (!p || p.length < 2) continue;
      const px = cx + p[0] * 1.35;
      const py = cy + p[1] * 1.35;
      if (i === 0) ctx.moveTo(px, py);
      else ctx.lineTo(px, py);
    }
    ctx.stroke();

    // Inner cyan route line
    ctx.beginPath();
    ctx.strokeStyle = darkMode ? '#00E5FF' : '#1A73E8';
    ctx.lineWidth = 7;
    for (let j = 0; j < points.length; j++) {
      const q = points[j];
      if (!q || q.length < 2) continue;
      const qx = cx + q[0] * 1.35;
      const qy = cy + q[1] * 1.35;
      if (j === 0) ctx.moveTo(qx, qy);
      else ctx.lineTo(qx, qy);
    }
    ctx.stroke();
  }

  // Directional navigation puck
  ctx.beginPath();
  ctx.arc(cx, cy, 19, 0, Math.PI * 2);
  ctx.fillStyle = darkMode ? 'rgba(0,229,255,0.28)' : 'rgba(26,115,232,0.25)';
  ctx.fill();

  ctx.beginPath();
  ctx.moveTo(cx, cy - 15);
  ctx.lineTo(cx + 11, cy + 11);
  ctx.lineTo(cx, cy + 5);
  ctx.lineTo(cx - 11, cy + 11);
  ctx.closePath();
  ctx.fillStyle = '#00FF88';
  ctx.fill();
  ctx.strokeStyle = '#FFFFFF';
  ctx.lineWidth = 2.5;
  ctx.stroke();
}

export function drawCompassDial(ctx, size, headingDeg, darkMode) {
  if (!ctx) return;
  const s = size || 120;
  const cx = s / 2;
  const cy = s / 2;
  const r = s / 2 - 6;

  ctx.clearRect(0, 0, s, s);

  // Outer ring
  ctx.beginPath();
  ctx.arc(cx, cy, r, 0, Math.PI * 2);
  ctx.strokeStyle = darkMode ? '#1E344D' : '#B8C7D6';
  ctx.lineWidth = 3;
  ctx.stroke();

  // Rotate ticks opposite to heading so North rotates around dial
  const rad = (-headingDeg * Math.PI) / 180;
  for (let i = 0; i < 8; i++) {
    const a = rad + (i * Math.PI) / 4 - Math.PI / 2;
    const inner = i % 2 === 0 ? r - 11 : r - 6;
    ctx.beginPath();
    ctx.moveTo(cx + inner * Math.cos(a), cy + inner * Math.sin(a));
    ctx.lineTo(cx + r * Math.cos(a), cy + r * Math.sin(a));
    ctx.strokeStyle = i === 0 ? '#FF3B30' : (darkMode ? '#6E859E' : '#4A6075');
    ctx.lineWidth = i === 0 ? 3.5 : 2;
    ctx.stroke();
  }

  // North needle (red)
  const na = rad - Math.PI / 2;
  ctx.beginPath();
  ctx.moveTo(cx + (r - 16) * Math.cos(na), cy + (r - 16) * Math.sin(na));
  ctx.lineTo(cx + 8 * Math.cos(na + Math.PI / 2), cy + 8 * Math.sin(na + Math.PI / 2));
  ctx.lineTo(cx + 8 * Math.cos(na - Math.PI / 2), cy + 8 * Math.sin(na - Math.PI / 2));
  ctx.closePath();
  ctx.fillStyle = '#FF3B30';
  ctx.fill();

  // South needle
  const sa = na + Math.PI;
  ctx.beginPath();
  ctx.moveTo(cx + (r - 20) * Math.cos(sa), cy + (r - 20) * Math.sin(sa));
  ctx.lineTo(cx + 8 * Math.cos(na + Math.PI / 2), cy + 8 * Math.sin(na + Math.PI / 2));
  ctx.lineTo(cx + 8 * Math.cos(na - Math.PI / 2), cy + 8 * Math.sin(na - Math.PI / 2));
  ctx.closePath();
  ctx.fillStyle = darkMode ? '#9FB3C8' : '#3E5266';
  ctx.fill();

  // Center pivot
  ctx.beginPath();
  ctx.arc(cx, cy, 4.5, 0, Math.PI * 2);
  ctx.fillStyle = darkMode ? '#FFFFFF' : '#0B121C';
  ctx.fill();
}
