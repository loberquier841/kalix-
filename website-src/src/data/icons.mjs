/* ============================================================================
   Icônes (trait 1,75 px, coins arrondis, grille 24 px) et illustrations d'appareils.
   Un seul style d'icônes sur tout le site (cahier des charges §15).
   ========================================================================== */

export const icons = {
  wallet: '<rect x="3" y="6" width="18" height="13" rx="2.5"/><path d="M3 10h18M16.5 14.5h1.5"/>',
  layers: '<path d="m12 3 9 5-9 5-9-5z"/><path d="m3 13 9 5 9-5"/>',
  list: '<path d="M8 6h13M8 12h13M8 18h13M3.5 6h.01M3.5 12h.01M3.5 18h.01"/>',
  swap: '<path d="M7 7h12l-3-3M17 17H5l3 3"/>',
  tag: '<path d="M3 12V4.5A1.5 1.5 0 0 1 4.5 3H12l9 9-9 9z"/><circle cx="7.5" cy="7.5" r="1.2"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  globe: '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c2.5 2.6 3.8 5.6 3.8 9S14.5 18.4 12 21c-2.5-2.6-3.8-5.6-3.8-9S9.5 5.6 12 3z"/>',
  search: '<circle cx="11" cy="11" r="7"/><path d="m20.5 20.5-4-4"/>',
  target: '<circle cx="12" cy="12" r="9"/><circle cx="12" cy="12" r="5"/><circle cx="12" cy="12" r="1.2"/>',
  pie: '<path d="M12 3v9h9a9 9 0 1 1-9-9z"/><path d="M15.5 3.6A9 9 0 0 1 20.4 8.5H15.5z"/>',
  line: '<path d="M3 3v18h18"/><path d="m7 15 4-5 3 3 5-7"/>',
  calendar: '<rect x="3" y="5" width="18" height="16" rx="2.5"/><path d="M3 10h18M8 3v4M16 3v4"/>',
  bell: '<path d="M6 9a6 6 0 1 1 12 0c0 6 2 7 2 7H4s2-1 2-7z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
  repeat: '<path d="m17 2 3 3-3 3"/><path d="M4 11V9a4 4 0 0 1 4-4h12"/><path d="m7 22-3-3 3-3"/><path d="M20 13v2a4 4 0 0 1-4 4H4"/>',
  savings: '<ellipse cx="12" cy="6" rx="7" ry="3"/><path d="M5 6v6c0 1.7 3.1 3 7 3s7-1.3 7-3V6"/><path d="M5 12v6c0 1.7 3.1 3 7 3s7-1.3 7-3v-6"/>',
  database: '<ellipse cx="12" cy="6" rx="7" ry="3"/><path d="M5 6v6c0 1.7 3.1 3 7 3s7-1.3 7-3V6"/><path d="M5 12v6c0 1.7 3.1 3 7 3s7-1.3 7-3v-6"/>',
  shield: '<path d="M12 3 4 6v6c0 5 3.5 8 8 9 4.5-1 8-4 8-9V6z"/><path d="m9 12 2 2 4-4"/>',
  lock: '<rect x="5" y="11" width="14" height="10" rx="2.5"/><path d="M8 11V8a4 4 0 0 1 8 0v3"/>',
  key: '<circle cx="8" cy="15" r="4"/><path d="m11 12 9-9M16 7l3 3"/>',
  sparkle: '<path d="m12 3 1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z"/><path d="m19 16 .8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z"/>',
  bank: '<path d="m3 10 9-6 9 6"/><path d="M5 10v8M9.7 10v8M14.3 10v8M19 10v8M3 21h18"/>',
  download: '<path d="M12 4v11m0 0-4-4m4 4 4-4M4 20h16"/>',
  upload: '<path d="M12 16V5m0 0-4 4m4-4 4 4M4 20h16"/>',
  monitor: '<rect x="3" y="4" width="18" height="12.5" rx="2.5"/><path d="M8 21h8M12 16.5V21"/>',
  laptop: '<rect x="4.5" y="5" width="15" height="10.5" rx="2"/><path d="M2.5 19h19"/>',
  phone: '<rect x="7" y="2.5" width="10" height="19" rx="2.8"/><path d="M11 18.3h2"/>',
  tablet: '<rect x="4" y="3" width="16" height="18" rx="2.8"/><path d="M11 18h2"/>',
  terminal: '<rect x="3" y="4" width="18" height="16" rx="2.5"/><path d="m7 9.5 3 2.5-3 2.5M13 15h4"/>',
  check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/>',
  alert: '<path d="M12 3.5 2.8 19.5h18.4z"/><path d="M12 10v4.5M12 17.2h.01"/>',
  external: '<path d="M14 4h6v6M20 4l-9 9M18 14v5a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V7a1 1 0 0 1 1-1h5"/>',
  flask: '<path d="M9 3h6M10 3v6l-5.2 9.2A2 2 0 0 0 6.5 21h11a2 2 0 0 0 1.7-2.8L14 9V3"/><path d="M7.5 15h9"/>',
  help: '<circle cx="12" cy="12" r="9"/><path d="M9.6 9.4a2.5 2.5 0 1 1 3.5 2.3c-.7.4-1.1.9-1.1 1.8M12 17h.01"/>',
  eye: '<path d="M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
  wifioff: '<path d="M3 3l18 18"/><path d="M5 12.6a10 10 0 0 1 3-1.9M10 5.3A15 15 0 0 1 22 8.8M19 12.6a10 10 0 0 0-3.7-2.3M8.5 16.1a5 5 0 0 1 7 0M12 20h.01"/>',
  close: '<path d="M6 6l12 12M18 6 6 18"/>',
  arrow: '<path d="M5 12h14M13 6l6 6-6 6"/>',
  home: '<path d="m3 11 9-8 9 8"/><path d="M5 10v10h14V10"/>',
  sliders: '<path d="M4 6h10M18 6h2M4 12h2M10 12h10M4 18h12M20 18h0"/><circle cx="16" cy="6" r="2"/><circle cx="8" cy="12" r="2"/><circle cx="18" cy="18" r="2"/>',
  doc: '<path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4M9 12h6M9 16h6"/>',
};

/* Illustrations d'appareils — formes simples, couleurs de la marque, valeurs fictives. */
const U = {
  bars: (x, y, w) => `<rect x="${x}" y="${y}" width="${w}" height="4" rx="2" fill="#C9D3EC"/>`,
};
function ui(x, y, w, h) {
  // mini-interface : carte de solde + graphique + deux lignes
  const g = w / 100;
  return `<rect x="${x + 6 * g}" y="${y + 6 * g}" width="${40 * g}" height="${14 * g}" rx="${3 * g}" fill="#3158CF"/>
  <rect x="${x + 50 * g}" y="${y + 6 * g}" width="${20 * g}" height="${14 * g}" rx="${3 * g}" fill="#EAF0FF"/>
  <rect x="${x + 74 * g}" y="${y + 6 * g}" width="${20 * g}" height="${14 * g}" rx="${3 * g}" fill="#EEEAFD"/>
  <path d="M${x + 8 * g} ${y + h - 14 * g}l${14 * g} ${-10 * g} ${12 * g} ${6 * g} ${16 * g} ${-14 * g} ${14 * g} ${8 * g} ${18 * g} ${-12 * g}" fill="none" stroke="#5278F6" stroke-width="${2.2 * g}" stroke-linecap="round" stroke-linejoin="round"/>
  <rect x="${x + 6 * g}" y="${y + h - 6 * g}" width="${50 * g}" height="${3 * g}" rx="${1.5 * g}" fill="#D0D7E3"/>`;
}
function phone(portraitW, h, notch) {
  const x = (120 - portraitW) / 2, y = 8;
  return `<svg viewBox="0 0 120 150" role="presentation" focusable="false"><rect x="${x}" y="${y}" width="${portraitW}" height="${h}" rx="14" fill="#fff" stroke="#172033" stroke-width="3"/>
  <rect x="${x + 5}" y="${y + 6}" width="${portraitW - 10}" height="${h - 12}" rx="9" fill="#F7F9FC"/>
  ${notch ? `<rect x="52" y="${y + 9}" width="16" height="5" rx="2.5" fill="#172033"/>` : `<circle cx="60" cy="${y + 11}" r="2.2" fill="#172033"/>`}
  ${ui(x + 8, y + 24, portraitW - 16, h - 40)}</svg>`;
}
export function deviceArt(id) {
  switch (id) {
    case 'windows':
      return `<svg viewBox="0 0 240 150" role="presentation" focusable="false"><rect x="30" y="12" width="180" height="108" rx="9" fill="#fff" stroke="#172033" stroke-width="3"/><rect x="37" y="19" width="166" height="94" rx="5" fill="#F7F9FC"/>${ui(44, 26, 152, 80)}<path d="M96 120h48l6 14H90z" fill="#D0D7E3"/><rect x="78" y="134" width="84" height="5" rx="2.5" fill="#172033"/></svg>`;
    case 'mac':
      return `<svg viewBox="0 0 240 150" role="presentation" focusable="false"><rect x="48" y="16" width="144" height="94" rx="8" fill="#fff" stroke="#172033" stroke-width="3"/><rect x="55" y="23" width="130" height="80" rx="4" fill="#F7F9FC"/>${ui(60, 28, 120, 70)}<path d="M26 118h188l-10 14a6 6 0 0 1-5 3H41a6 6 0 0 1-5-3z" fill="#D0D7E3" stroke="#172033" stroke-width="3" stroke-linejoin="round"/></svg>`;
    case 'linux':
      return `<svg viewBox="0 0 240 150" role="presentation" focusable="false"><rect x="30" y="12" width="180" height="108" rx="9" fill="#fff" stroke="#172033" stroke-width="3"/><rect x="37" y="19" width="166" height="94" rx="5" fill="#F7F9FC"/><rect x="44" y="26" width="64" height="80" rx="4" fill="#172033"/><path d="m52 44 8 6-8 6M66 58h18" fill="none" stroke="#9CB4FF" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/><rect x="52" y="70" width="40" height="4" rx="2" fill="#5278F6"/><rect x="52" y="80" width="28" height="4" rx="2" fill="#8B75E8"/>${ui(112, 26, 84, 80)}<path d="M96 120h48l6 14H90z" fill="#D0D7E3"/><rect x="78" y="134" width="84" height="5" rx="2.5" fill="#172033"/></svg>`;
    case 'android-phone':
      return phone(62, 132, false);
    case 'iphone':
      return phone(62, 132, true);
    case 'android-tablet':
      return `<svg viewBox="0 0 240 150" role="presentation" focusable="false"><rect x="34" y="18" width="172" height="116" rx="12" fill="#fff" stroke="#172033" stroke-width="3"/><rect x="42" y="26" width="156" height="100" rx="6" fill="#F7F9FC"/><circle cx="198" cy="76" r="2.3" fill="#172033" transform="translate(-4 0)"/>${ui(48, 32, 138, 88)}</svg>`;
    case 'ipad':
      return `<svg viewBox="0 0 240 150" role="presentation" focusable="false"><rect x="62" y="6" width="116" height="138" rx="12" fill="#fff" stroke="#172033" stroke-width="3"/><rect x="70" y="14" width="100" height="122" rx="6" fill="#F7F9FC"/><circle cx="120" cy="10" r="1.8" fill="#172033"/>${ui(75, 20, 90, 110)}</svg>`;
    default:
      return '';
  }
}
