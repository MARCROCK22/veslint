// The flags are characters: a surrogate without its pair is one, and so is a pair.
export const a = new RegExp('a', '\ud83d');
export const b = new RegExp('a', '\ud83d\ud83d');
export const c = new RegExp('a', 'é😀');
export const d = new RegExp('a', 'éé');
export const e = new RegExp('a', '😀😀');
export const f = new RegExp('a', '\ude00');
export const g = new RegExp('a', 'gÉ');
