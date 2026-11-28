// Small SVG charts for the Progress screen and the delivery result. They return markup and draw nothing themselves.

const W = 420;
const H = 160;
const PAD = { left: 30, right: 8, top: 10, bottom: 22 };

const fmtDay = (date) => date.toLocaleDateString(undefined, { day: 'numeric', month: 'short' });
const plotW = W - PAD.left - PAD.right;
const plotH = H - PAD.top - PAD.bottom;

const niceMax = (value, step) => Math.max(step, Math.ceil(value / step) * step);

/** The axes: grid lines with their numbers, and the dates along the bottom. `yOf` maps a value to a height. */
function frame(yOf, ticks, body, dates, label) {
  const grid = ticks
    .map((t) => `<line x1="${PAD.left}" x2="${W - PAD.right}" y1="${yOf(t)}" y2="${yOf(t)}" class="grid"/><text x="${PAD.left - 6}" y="${yOf(t) + 3}" text-anchor="end">${t}</text>`)
    .join('');
  const last = dates.length - 1;
  const labels = [0, Math.floor(last / 3), Math.floor((last * 2) / 3), last]
    .map((i) => `<text x="${PAD.left + (i + 0.5) * (plotW / dates.length)}" y="${H - 5}" text-anchor="middle">${fmtDay(dates[i])}</text>`)
    .join('');
  return `<svg viewBox="0 0 ${W} ${H}" class="chart" role="img" aria-label="${label}" preserveAspectRatio="xMidYMid meet">${grid}${body}${labels}</svg>`;
}

const scale = (min, max) => (v) => PAD.top + plotH - ((v - min) / (max - min)) * plotH;
const quarters = (min, max) => [0, 1, 2, 3, 4].map((k) => Math.round((min + ((max - min) * k) / 4) * 10) / 10);

/** Bars per day, with an optional dashed target line. */
export function bars(days, { target = null, label = 'Words spoken per day' } = {}) {
  const values = days.map((d) => d.words);
  const max = niceMax(Math.max(target || 0, ...values), 100);
  const y = scale(0, max);
  const slot = plotW / days.length;
  const body =
    values.map((v, i) => `<rect x="${PAD.left + i * slot + slot * 0.18}" y="${y(v)}" width="${slot * 0.64}" height="${PAD.top + plotH - y(v)}" rx="3" class="bar"><title>${fmtDay(days[i].date)}: ${v} words</title></rect>`).join('') +
    (target ? `<line x1="${PAD.left}" x2="${W - PAD.right}" y1="${y(target)}" y2="${y(target)}" class="target"/>` : '');
  return frame(y, quarters(0, max), body, days.map((d) => d.date), label);
}

/** A smooth line through the days that have a value, with an optional shaded area, band or dashed target. */
export function line(days, key, { max: forcedMax, min = 0, step = 2, area = false, target = null, band = null, label = '' } = {}) {
  const values = days.map((d) => d[key]);
  const max = forcedMax ?? niceMax(Math.max(target || 0, ...values.filter((v) => v != null), 1), step);
  const y = scale(min, max);
  const slot = plotW / days.length;
  const x = (i) => PAD.left + (i + 0.5) * slot;

  // Runs of consecutive days that have a value: a missing day breaks the line.
  const runs = [];
  let current = [];
  values.forEach((v, i) => {
    if (v == null) {
      if (current.length) runs.push(current);
      current = [];
    } else current.push([i, v]);
  });
  if (current.length) runs.push(current);

  const curve = (points) =>
    points
      .map(([i, v], k) => {
        if (k === 0) return `M${x(i)},${y(v)}`;
        const [previous, before] = points[k - 1];
        const mid = (x(previous) + x(i)) / 2;
        return `C${mid},${y(before)} ${mid},${y(v)} ${x(i)},${y(v)}`;
      })
      .join(' ');

  const body =
    (band ? `<rect x="${PAD.left}" width="${plotW}" y="${y(band[1])}" height="${y(band[0]) - y(band[1])}" class="band"/>` : '') +
    (target != null ? `<line x1="${PAD.left}" x2="${W - PAD.right}" y1="${y(target)}" y2="${y(target)}" class="target"/>` : '') +
    runs
      .map((points) => {
        const path = curve(points);
        const first = points[0][0];
        const last = points[points.length - 1][0];
        const fill = area && points.length > 1 ? `<path d="${path} L${x(last)},${y(min)} L${x(first)},${y(min)} Z" class="area"/>` : '';
        const dots = points.map(([i, v]) => `<circle cx="${x(i)}" cy="${y(v)}" r="2.8" class="dot"><title>${fmtDay(days[i].date)}: ${Math.round(v * 10) / 10}</title></circle>`).join('');
        return `${fill}<path d="${path}" class="line"/>${dots}`;
      })
      .join('');
  return frame(y, quarters(min, max), body, days.map((d) => d.date), label);
}

/** Horizontal bars for the fillers used most. */
export function hbars(pairs, limit = 5) {
  const list = pairs.slice(0, limit);
  const max = Math.max(...list.map(([, n]) => n), 1);
  return `<ul class="hbars">${list
    .map(([word, n], i) => `<li><span class="hb-word">${word}</span><span class="hb-track"><span class="hb-fill ${i === 0 ? 'top' : ''}" style="width:${(n / max) * 100}%"></span></span><span class="hb-n">${n}</span></li>`)
    .join('')}</ul>`;
}

/** How a talk went: green where you spoke, amber where you paused, and the pitch line under it. */
export function talkShape(stats) {
  const { activity, contour } = stats;
  if (!activity?.length) return '';
  const w = 600;
  const slot = w / activity.length;
  const runs = [];
  activity.forEach((on, i) => {
    const last = runs[runs.length - 1];
    if (last && last.on === on) last.end = i + 1;
    else runs.push({ on, start: i, end: i + 1 });
  });
  // Quiet stretches at either end are not pauses.
  const bars = runs
    .map((run, k) => {
      const edge = k === 0 || k === runs.length - 1;
      if (!run.on && edge) return '';
      return `<rect x="${run.start * slot}" y="4" width="${(run.end - run.start) * slot}" height="12" rx="3" class="${run.on ? 'speak' : 'pause'}"/>`;
    })
    .join('');
  const values = contour.filter((v) => v != null);
  const lo = Math.min(...values, -3);
  const hi = Math.max(...values, 3);
  const y = (v) => 70 - ((v - lo) / (hi - lo || 1)) * 40;
  const segments = [];
  let current = [];
  contour.forEach((v, i) => {
    if (v == null) {
      if (current.length > 1) segments.push(current);
      current = [];
    } else current.push(`${(i + 0.5) * slot},${y(v).toFixed(1)}`);
  });
  if (current.length > 1) segments.push(current);
  const pitch = segments.map((s) => `<polyline points="${s.join(' ')}" class="pitch"/>`).join('');
  return `<svg viewBox="0 0 ${w} 84" class="shape" role="img" aria-label="When you spoke and paused, and how your pitch moved">${bars}${pitch}</svg>`;
}
