declare const values: Set<string>;
declare const flag: boolean;
declare const maybe: boolean | undefined;
declare const text: string;
declare const object: { value: boolean; list?: { enabled: boolean } };
declare function read(): boolean;
declare function fetchFlag(): Promise<boolean>;

export const membership = [values.has('a') === true, values.has('b') === false, values.delete('c') === false];
export const literalFirst = [true === flag, false === flag, true !== flag, false !== flag];
export const both = [true === true, false !== true];
export const loose = [flag == true, flag != false];
export const nullable = [maybe === true, maybe !== false, object.list?.enabled === true];
export const negated = [(text === 'x') === false, (flag && read()) === false, !flag === false, !flag !== false];
export const typed = [(flag as boolean) === true, flag! === false, (<boolean>flag) !== true];
export const comments = [
	flag /* keep */ === true,
	flag === /* keep */ true,
	(/* keep */ flag) === true,
	(/* keep */ flag) === false,
	(flag /* keep */) !== true,
];
export function compact() {
	return(flag) === true;
}
export function compactNegated() {
	return(flag)===false;
}
export const typeofFlag = typeof(flag) === 'boolean' === true;
export const grouped = [(flag === true) === true, ((flag) === true) !== true];
export const conditional = (flag ? read() : text === 'y') === true ? 1 : 2;
export const removed = delete ((object.value as boolean) === true);
export const removedNegated = delete ((object.value as boolean) === false);
export function* generate(): Generator<number, void, boolean> {
	const a = ((yield 1) === true) === true;
	const b = (function* () { yield 1; } && flag) === true;
	const c = !(yield 2) === true;
	if (a || b || c) yield 3;
}
export async function wait() {
	if ((await fetchFlag()) === true) return 1;
	if (await fetchFlag() === false) return 2;
	return 3;
}
let state = 0
state++
(flag === true) === false
state++
;[1].includes(1) === true
read() === true
export const inArrow = () => ({}).hasOwnProperty('a') === true;
export const assigned = (object.value = flag) === true;
export const run = (callback = (() => 'text') as unknown as () => boolean) => callback() === true;
export const parameter = ({ bar = false }: { bar?: boolean }) => bar === false;
export const mixed = ({ bar = false }: { bar?: boolean | 'baz' }) => bar === false;
if (flag === true) state++;
while (flag !== false) state--;
export { state };

// An expression of many levels (upstream's stack has room for some thousands of them).
declare const far: number;
if ((far > 0 && far > 1 && far > 2 && far > 3 && far > 4 && far > 5 && far > 6 && far > 7 && far > 8 && far > 9 && far > 10 && far > 11 && far > 12 && far > 13 && far > 14 && far > 15 && far > 16 && far > 17 && far > 18 && far > 19 && far > 20 && far > 21 && far > 22 && far > 23 && far > 24 && far > 25 && far > 26 && far > 27 && far > 28 && far > 29 && far > 30 && far > 31 && far > 32 && far > 33 && far > 34 && far > 35 && far > 36 && far > 37 && far > 38 && far > 39 && far > 40 && far > 41 && far > 42 && far > 43 && far > 44 && far > 45 && far > 46 && far > 47 && far > 48 && far > 49 && far > 50 && far > 51 && far > 52 && far > 53 && far > 54 && far > 55 && far > 56 && far > 57 && far > 58 && far > 59 && far > 60 && far > 61 && far > 62 && far > 63 && far > 64 && far > 65 && far > 66 && far > 67 && far > 68 && far > 69 && far > 70 && far > 71 && far > 72 && far > 73 && far > 74 && far > 75 && far > 76 && far > 77 && far > 78 && far > 79 && far > 80 && far > 81 && far > 82 && far > 83 && far > 84 && far > 85 && far > 86 && far > 87 && far > 88 && far > 89 && far > 90 && far > 91 && far > 92 && far > 93 && far > 94 && far > 95 && far > 96 && far > 97 && far > 98 && far > 99 && far > 100 && far > 101 && far > 102 && far > 103 && far > 104 && far > 105 && far > 106 && far > 107 && far > 108 && far > 109 && far > 110 && far > 111 && far > 112 && far > 113 && far > 114 && far > 115 && far > 116 && far > 117 && far > 118 && far > 119 && far > 120 && far > 121 && far > 122 && far > 123 && far > 124 && far > 125 && far > 126 && far > 127 && far > 128 && far > 129 && far > 130 && far > 131 && far > 132 && far > 133 && far > 134 && far > 135 && far > 136 && far > 137 && far > 138 && far > 139 && far > 140 && far > 141 && far > 142 && far > 143 && far > 144 && far > 145 && far > 146 && far > 147 && far > 148 && far > 149 && far > 150 && far > 151 && far > 152 && far > 153 && far > 154 && far > 155 && far > 156 && far > 157 && far > 158 && far > 159 && far > 160 && far > 161 && far > 162 && far > 163 && far > 164 && far > 165 && far > 166 && far > 167 && far > 168 && far > 169 && far > 170 && far > 171 && far > 172 && far > 173 && far > 174 && far > 175 && far > 176 && far > 177 && far > 178 && far > 179 && far > 180 && far > 181 && far > 182 && far > 183 && far > 184 && far > 185 && far > 186 && far > 187 && far > 188 && far > 189 && far > 190 && far > 191 && far > 192 && far > 193 && far > 194 && far > 195 && far > 196 && far > 197 && far > 198 && far > 199 && far > 200 && far > 201 && far > 202 && far > 203 && far > 204 && far > 205 && far > 206 && far > 207 && far > 208 && far > 209 && far > 210 && far > 211 && far > 212 && far > 213 && far > 214 && far > 215 && far > 216 && far > 217 && far > 218 && far > 219 && far > 220 && far > 221 && far > 222 && far > 223 && far > 224 && far > 225 && far > 226 && far > 227 && far > 228 && far > 229 && far > 230 && far > 231 && far > 232 && far > 233 && far > 234 && far > 235 && far > 236 && far > 237 && far > 238 && far > 239 && far > 240 && far > 241 && far > 242 && far > 243 && far > 244 && far > 245 && far > 246 && far > 247 && far > 248 && far > 249 && far > 250 && far > 251 && far > 252 && far > 253 && far > 254 && far > 255 && far > 256 && far > 257 && far > 258 && far > 259 && far > 260 && far > 261 && far > 262 && far > 263 && far > 264 && far > 265 && far > 266 && far > 267 && far > 268 && far > 269 && far > 270 && far > 271 && far > 272 && far > 273 && far > 274 && far > 275 && far > 276 && far > 277 && far > 278 && far > 279 && far > 280 && far > 281 && far > 282 && far > 283 && far > 284 && far > 285 && far > 286 && far > 287 && far > 288 && far > 289 && far > 290 && far > 291 && far > 292 && far > 293 && far > 294 && far > 295 && far > 296 && far > 297 && far > 298 && far > 299) === true) far.toFixed();
const farBoolean0 = far > 1;
const farBoolean1 = farBoolean0;
const farBoolean2 = farBoolean1;
const farBoolean3 = farBoolean2;
const farBoolean4 = farBoolean3;
const farBoolean5 = farBoolean4;
const farBoolean6 = farBoolean5;
const farBoolean7 = farBoolean6;
const farBoolean8 = farBoolean7;
const farBoolean9 = farBoolean8;
const farBoolean10 = farBoolean9;
const farBoolean11 = farBoolean10;
const farBoolean12 = farBoolean11;
const farBoolean13 = farBoolean12;
const farBoolean14 = farBoolean13;
const farBoolean15 = farBoolean14;
const farBoolean16 = farBoolean15;
const farBoolean17 = farBoolean16;
const farBoolean18 = farBoolean17;
const farBoolean19 = farBoolean18;
const farBoolean20 = farBoolean19;
const farBoolean21 = farBoolean20;
const farBoolean22 = farBoolean21;
const farBoolean23 = farBoolean22;
const farBoolean24 = farBoolean23;
const farBoolean25 = farBoolean24;
const farBoolean26 = farBoolean25;
const farBoolean27 = farBoolean26;
const farBoolean28 = farBoolean27;
const farBoolean29 = farBoolean28;
const farBoolean30 = farBoolean29;
const farBoolean31 = farBoolean30;
const farBoolean32 = farBoolean31;
const farBoolean33 = farBoolean32;
const farBoolean34 = farBoolean33;
const farBoolean35 = farBoolean34;
const farBoolean36 = farBoolean35;
const farBoolean37 = farBoolean36;
const farBoolean38 = farBoolean37;
const farBoolean39 = farBoolean38;
const farBoolean40 = farBoolean39;
const farBoolean41 = farBoolean40;
const farBoolean42 = farBoolean41;
const farBoolean43 = farBoolean42;
const farBoolean44 = farBoolean43;
const farBoolean45 = farBoolean44;
const farBoolean46 = farBoolean45;
const farBoolean47 = farBoolean46;
const farBoolean48 = farBoolean47;
const farBoolean49 = farBoolean48;
const farBoolean50 = farBoolean49;
const farBoolean51 = farBoolean50;
const farBoolean52 = farBoolean51;
const farBoolean53 = farBoolean52;
const farBoolean54 = farBoolean53;
const farBoolean55 = farBoolean54;
const farBoolean56 = farBoolean55;
const farBoolean57 = farBoolean56;
const farBoolean58 = farBoolean57;
const farBoolean59 = farBoolean58;
const farBoolean60 = farBoolean59;
const farBoolean61 = farBoolean60;
const farBoolean62 = farBoolean61;
const farBoolean63 = farBoolean62;
const farBoolean64 = farBoolean63;
const farBoolean65 = farBoolean64;
const farBoolean66 = farBoolean65;
const farBoolean67 = farBoolean66;
const farBoolean68 = farBoolean67;
const farBoolean69 = farBoolean68;
const farBoolean70 = farBoolean69;
const farBoolean71 = farBoolean70;
const farBoolean72 = farBoolean71;
const farBoolean73 = farBoolean72;
const farBoolean74 = farBoolean73;
const farBoolean75 = farBoolean74;
const farBoolean76 = farBoolean75;
const farBoolean77 = farBoolean76;
const farBoolean78 = farBoolean77;
const farBoolean79 = farBoolean78;
const farBoolean80 = farBoolean79;
const farBoolean81 = farBoolean80;
const farBoolean82 = farBoolean81;
const farBoolean83 = farBoolean82;
const farBoolean84 = farBoolean83;
const farBoolean85 = farBoolean84;
const farBoolean86 = farBoolean85;
const farBoolean87 = farBoolean86;
const farBoolean88 = farBoolean87;
const farBoolean89 = farBoolean88;
const farBoolean90 = farBoolean89;
const farBoolean91 = farBoolean90;
const farBoolean92 = farBoolean91;
const farBoolean93 = farBoolean92;
const farBoolean94 = farBoolean93;
const farBoolean95 = farBoolean94;
const farBoolean96 = farBoolean95;
const farBoolean97 = farBoolean96;
const farBoolean98 = farBoolean97;
const farBoolean99 = farBoolean98;
const farBoolean100 = farBoolean99;
const farBoolean101 = farBoolean100;
const farBoolean102 = farBoolean101;
const farBoolean103 = farBoolean102;
const farBoolean104 = farBoolean103;
const farBoolean105 = farBoolean104;
const farBoolean106 = farBoolean105;
const farBoolean107 = farBoolean106;
const farBoolean108 = farBoolean107;
const farBoolean109 = farBoolean108;
const farBoolean110 = farBoolean109;
const farBoolean111 = farBoolean110;
const farBoolean112 = farBoolean111;
const farBoolean113 = farBoolean112;
const farBoolean114 = farBoolean113;
const farBoolean115 = farBoolean114;
const farBoolean116 = farBoolean115;
const farBoolean117 = farBoolean116;
const farBoolean118 = farBoolean117;
const farBoolean119 = farBoolean118;
const farBoolean120 = farBoolean119;
const farBoolean121 = farBoolean120;
const farBoolean122 = farBoolean121;
const farBoolean123 = farBoolean122;
const farBoolean124 = farBoolean123;
const farBoolean125 = farBoolean124;
const farBoolean126 = farBoolean125;
const farBoolean127 = farBoolean126;
const farBoolean128 = farBoolean127;
const farBoolean129 = farBoolean128;
const farBoolean130 = farBoolean129;
const farBoolean131 = farBoolean130;
const farBoolean132 = farBoolean131;
const farBoolean133 = farBoolean132;
const farBoolean134 = farBoolean133;
const farBoolean135 = farBoolean134;
const farBoolean136 = farBoolean135;
const farBoolean137 = farBoolean136;
const farBoolean138 = farBoolean137;
const farBoolean139 = farBoolean138;
const farBoolean140 = farBoolean139;
const farBoolean141 = farBoolean140;
const farBoolean142 = farBoolean141;
const farBoolean143 = farBoolean142;
const farBoolean144 = farBoolean143;
const farBoolean145 = farBoolean144;
const farBoolean146 = farBoolean145;
const farBoolean147 = farBoolean146;
const farBoolean148 = farBoolean147;
const farBoolean149 = farBoolean148;
const farBoolean150 = farBoolean149;
if (farBoolean150 === true) far.toFixed();
