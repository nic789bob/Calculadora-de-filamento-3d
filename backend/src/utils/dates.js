/**
 * Utilidades de fechas compatibles 100% con el sistema de escritorio Distrito 3D
 * Formato oficial: YYYY-MM-DD hh:mm AM/PM (12 horas).
 */

function pad2(n) {
  return String(n).padStart(2, '0');
}

function fmtFechaAhora12h(date = new Date()) {
  const y = date.getFullYear();
  const m = pad2(date.getMonth() + 1);
  const d = pad2(date.getDate());
  let h = date.getHours();
  const min = pad2(date.getMinutes());
  const ampm = h >= 12 ? 'PM' : 'AM';
  h = h % 12;
  if (h === 0) h = 12;
  return `${y}-${m}-${d} ${pad2(h)}:${min} ${ampm}`;
}

function parseFechaHora(texto) {
  if (!texto) return null;
  if (texto instanceof Date && !Number.isNaN(texto.getTime())) {
    return { date: texto, hasTime: true };
  }

  let s = String(texto).trim().replace(/\s+/g, ' ');
  s = s.replace(/\s*a\.?\s*m\.?$/i, ' AM').replace(/\s*p\.?\s*m\.?$/i, ' PM');

  // YYYY-MM-DD hh:mm(:ss)? AM/PM
  let m = s.match(/^(\d{4})-(\d{2})-(\d{2})\s+(\d{1,2}):(\d{2})(?::(\d{2}))?\s+(AM|PM)$/i);
  if (m) {
    let hour = Number(m[4]);
    const ampm = m[7].toUpperCase();
    if (ampm === 'PM' && hour < 12) hour += 12;
    if (ampm === 'AM' && hour === 12) hour = 0;
    const dt = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), hour, Number(m[5]), Number(m[6] || 0));
    if (!Number.isNaN(dt.getTime())) return { date: dt, hasTime: true };
  }

  // YYYY-MM-DD HH:mm(:ss)? (24h)
  m = s.match(/^(\d{4})-(\d{2})-(\d{2})[T\s](\d{1,2}):(\d{2})(?::(\d{2}))?$/);
  if (m) {
    const dt = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), Number(m[4]), Number(m[5]), Number(m[6] || 0));
    if (!Number.isNaN(dt.getTime())) return { date: dt, hasTime: true };
  }

  // YYYY-MM-DD (solo fecha)
  m = s.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (m) {
    const dt = new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]), 0, 0, 0);
    if (!Number.isNaN(dt.getTime())) return { date: dt, hasTime: false };
  }

  return null;
}

function fmtFecha12h(texto) {
  if (!texto) return fmtFechaAhora12h();
  const parsed = parseFechaHora(texto);
  if (!parsed) return String(texto).trim();
  if (!parsed.hasTime) {
    const d = parsed.date;
    return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`;
  }
  return fmtFechaAhora12h(parsed.date);
}

function claveOrdenFechaIso(texto) {
  const parsed = parseFechaHora(texto);
  if (!parsed) return String(texto || '').trim();
  const d = parsed.date;
  const fecha = `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`;
  if (!parsed.hasTime) return `${fecha} 00:00:00`;
  return `${fecha} ${pad2(d.getHours())}:${pad2(d.getMinutes())}:${pad2(d.getSeconds())}`;
}

function extraerDiaIso(texto) {
  const parsed = parseFechaHora(texto);
  if (!parsed) {
    const s = String(texto || '').trim();
    return s.length >= 10 ? s.slice(0, 10) : s;
  }
  const d = parsed.date;
  return `${d.getFullYear()}-${pad2(d.getMonth() + 1)}-${pad2(d.getDate())}`;
}

module.exports = {
  fmtFechaAhora12h,
  fmtFecha12h,
  parseFechaHora,
  claveOrdenFechaIso,
  extraerDiaIso,
};
