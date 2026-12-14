export const a1 = /\p{L}\p{Letter}\P{Lu}/u;
export const a2 = /\p{gc=L}\p{General_Category=Letter}\P{gc=Uppercase_Letter}/u;
export const a3 = /\p{Script=Greek}\p{sc=Grek}\p{Script_Extensions=Greek}\p{scx=Grek}/u;
export const a4 = /\p{ASCII}\p{Alpha}\p{Alphabetic}\P{AHex}\p{ASCII_Hex_Digit}/u;
export const a5 = /[\p{Lu}\p{sc=Hira}]/v;
export const a6 = new RegExp('\\p{sc=Grek}\\p{gc=L}', 'u');
export const a7 = /\p{punct}\p{digit}\p{cntrl}\p{Combining_Mark}/u;
export const a8 = /\p{Basic_Emoji}\p{RGI_Emoji}/v;
export const a9 = new RegExp('\\p{sc=' + 'Grek}', 'u');
// Not reported.
export const b1 = /\p{L}/;
export const b2 = /\d\w./u;
