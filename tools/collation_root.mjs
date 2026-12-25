// The root collation of ICU 78.3 as the generators of collation/ read it from its FractionalUCA.txt:
// the collation elements of each mapping, with their weights (tools/gen_collation_table.mjs says how).
import fs from 'node:fs';

const hex = n => `U+${n.toString(16).toUpperCase().padStart(4, '0')}`;
const codePoints = text => [...text].map(c => c.codePointAt(0));

// The weight of a secondary or tertiary level that says nothing.
export const common = 0x0500;
// The fixed primaries (collation.h): the lead byte of the unassigned code points, and the elements of
// U+FFFD, U+FFFE and U+FFFF.
const unassignedLeadByte = 0xfe;
export const firstUnassignedPrimary = 0xfe040200;
const fffdPrimary = 0xfffd0000;
const mergeSeparatorPrimary = 0x02000000;
const maxPrimary = 0xffff0000;

export function readRoot(path) {
  const source = fs.readFileSync(path, 'utf8');

  // --- Han: the radical-stroke order. ---
  // Each [radical] line lists Han characters and ranges; the order is the order of the lines and of
  // the characters in them. A group is a run of characters in increasing order of `hanKey` (the
  // UCA's implicit order: the core ideographs, then the others, by code point); a Han primary is
  // the group, then the key.
  const isCoreHan = cp => (cp >= 0x4e00 && cp <= 0x9fff) || (cp >= 0xf900 && cp <= 0xfaff);
  const hanKey = cp => (isCoreHan(cp) ? 0 : 0x200000) + cp;
  const hanGroup = new Map();
  let unifiedIdeographs = null;
  {
    let group = -1;
    let ended = false;
    for (const line of source.split('\n')) {
      if (line.startsWith('[Unified_Ideograph ')) {
        unifiedIdeographs = new Set();
        for (const range of line.slice(19, line.indexOf(']')).trim().split(/\s+/)) {
          const [a, b] = range.split('..').map(h => parseInt(h, 16));
          for (let cp = a; cp <= (b ?? a); cp++) unifiedIdeographs.add(cp);
        }
        continue;
      }
      if (!line.startsWith('[radical ')) continue;
      if (line.startsWith('[radical end]')) {
        ended = true;
        continue;
      }
      const body = codePoints(line.slice(line.indexOf(':') + 1, line.lastIndexOf(']')));
      let previous = Infinity;
      for (let i = 0; i < body.length; i++) {
        const start = body[i];
        let end = start;
        if (body[i + 1] === 0x2d) {
          end = body[i + 2];
          i += 2;
        }
        for (let cp = start; cp <= end; cp++) {
          if (hanGroup.has(cp)) throw new Error(`${hex(cp)} twice in the radical-stroke order`);
          if (hanKey(cp) <= previous) group++;
          hanGroup.set(cp, group);
          previous = hanKey(cp);
        }
      }
    }
    if (!ended || !unifiedIdeographs) throw new Error('no [Unified_Ideograph] line or no [radical end]');
    if (hanGroup.size !== unifiedIdeographs.size || [...unifiedIdeographs].some(cp => !hanGroup.has(cp))) {
      throw new Error('the radical-stroke order does not list exactly the Unified_Ideograph characters');
    }
    if (group >= 2 ** 18) throw new Error('too many Han groups');
  }
  // The primaries of the Han characters, in their order (CollationBaseDataBuilder::initHanRanges and
  // Collation::incThreeBytePrimaryByOffset): every second one of three bytes, up to the lead byte of the
  // unassigned code points.
  const hanOrder = [...hanGroup.keys()].sort((a, b) => hanGroup.get(a) - hanGroup.get(b) || hanKey(a) - hanKey(b));
  const hanLeadByte = unassignedLeadByte - Math.ceil((hanOrder.length * 2 + 4) / (254 * 254));
  const hanPrimaries = new Map(hanOrder.map((cp, i) => {
    const third = Math.floor((i * 2) / 254);
    return [cp, ((hanLeadByte + Math.floor(third / 254)) * 256 + (third % 254) + 2) * 65536 + (((i * 2) % 254) + 2) * 256];
  }));

  // --- The mappings. ---
  function weight(field, maxBytes) {
    const bytes = field.trim() === '' ? [] : field.trim().split(/\s+/).map(h => parseInt(h, 16));
    if (bytes.length > maxBytes || bytes.some(b => !(b >= 0 && b <= 255))) throw new Error(`bad weight "${field}"`);
    let w = 0;
    for (let i = 0; i < maxBytes; i++) w = w * 256 + (bytes[i] ?? 0);
    return w;
  }
  // A collation element: {p, s, t} with the weights of ICU (32, 16 and 16 bits), and `han`, the
  // character whose primary it has.
  const singles = new Map(); // code point -> elements
  const contractions = []; // [code points, elements]
  const prefixed = []; // [prefix code points, code point, elements]
  function singleElement(cp) {
    if (singles.has(cp)) {
      const ces = singles.get(cp);
      if (ces.length !== 1) throw new Error(`[${hex(cp)}] is not one element`);
      return ces[0];
    }
    if (hanGroup.has(cp)) return { p: hanPrimaries.get(cp), s: common, t: common, han: cp };
    throw new Error(`[${hex(cp)}] has no element`);
  }
  function parseElements(field) {
    const out = [];
    const re = /\[([^\]]*)\]/g;
    let m;
    let rest = field;
    while ((m = re.exec(field))) {
      const parts = m[1].split(',');
      if (parts[0].trim().startsWith('U+')) {
        const base = singleElement(parseInt(parts[0].trim().slice(2), 16));
        if (parts.length === 1) out.push({ ...base });
        else if (parts.length === 2) out.push({ ...base, t: weight(parts[1], 2) });
        else if (parts.length === 3) out.push({ ...base, s: weight(parts[1], 2), t: weight(parts[2], 2) });
        else throw new Error(`bad element ${m[0]}`);
      } else {
        if (parts.length !== 3) throw new Error(`bad element ${m[0]}`);
        out.push({ p: weight(parts[0], 4), s: weight(parts[1], 2), t: weight(parts[2], 2) });
      }
      rest = rest.replace(m[0], '');
    }
    if (rest.trim() !== '' || out.length === 0) throw new Error(`bad elements "${field}"`);
    return out;
  }
  for (const raw of source.split('\n')) {
    const line = raw.replace(/#.*/, '').trim();
    if (line === '' || line.startsWith('[')) continue;
    const m = /^([0-9A-F]+(?: [0-9A-F]+)*)\s*(?:\|\s*([0-9A-F]+(?: [0-9A-F]+)*))?\s*;\s*(\[.*\])$/.exec(line);
    if (!m) throw new Error(`cannot read "${raw}"`);
    const first = m[1].split(' ').map(h => parseInt(h, 16));
    const prefix = m[2] === undefined ? null : first;
    const cps = m[2] === undefined ? first : m[2].split(' ').map(h => parseInt(h, 16));
    if (cps[0] === 0xfdd0 && cps.length > 1) continue; // inverse table only
    if (cps.length === 1 && cps[0] >= 0xfffd && cps[0] <= 0xffff) continue; // fixed below
    if (cps.length === 2 && cps[0] === 0xfdd1 && cps[1] === 0xfdd0) continue; // fixed below
    const ces = parseElements(m[3]);
    if (prefix) prefixed.push([prefix, cps, ces]);
    else if (cps.length > 1) contractions.push([cps, ces]);
    else {
      if (singles.has(cps[0])) throw new Error(`${hex(cps[0])} twice`);
      singles.set(cps[0], ces);
    }
  }
  singles.set(0xfffd, [{ p: fffdPrimary, s: common, t: common }]);
  singles.set(0xfffe, [{ p: mergeSeparatorPrimary, s: common, t: common }]);
  singles.set(0xffff, [{ p: maxPrimary, s: common, t: common }]);
  contractions.push([[0xfdd1, 0xfdd0], [{ p: firstUnassignedPrimary, s: common, t: common }]]);

  return { hanGroup, hanOrder, hanPrimaries, hanLeadByte, singles, contractions, prefixed };
}

// unassignedPrimary is the primary of a code point without a mapping
// (Collation::unassignedPrimaryFromCodePoint).
export function unassignedPrimary(cp) {
  const c = cp + 1;
  const third = Math.floor(c / 18);
  return ((unassignedLeadByte * 256 + 4 + (Math.floor(third / 254) % 251)) * 256 + 2 + (third % 254)) * 256 + 2 + (c % 18) * 14;
}
