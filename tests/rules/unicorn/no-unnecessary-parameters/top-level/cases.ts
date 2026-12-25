/* The cases that are only right at the top level of a file. */
export {};

// enums and namespaces
function format1(value) { return () => value; } const callbacks1 = [format1(Options1), format1(Options1)]; enum Options1 { value } callbacks1.map(callback => callback());
function format2(value) { return () => value; } const callbacks2 = [format2(Options2)]; enum Options2 { value } callbacks2.push(format2(Options2)); callbacks2.map(callback => callback());
function format3(value) { return () => value; } const callbacks3 = [format3(Options3), format3(Options3)]; namespace Options3 { export const value = 1; } callbacks3.map(callback => callback());
function format4(value) { return () => value; } const callbacks4 = [format4(Options4)]; namespace Options4 { export const value = 1; } callbacks4.push(format4(Options4)); callbacks4.map(callback => callback());

// ambient declarations
declare function callback5(): number; function format5(value) { return () => value; } const values5 = [format5(callback5), format5(callback5)]; globalThis.callback5 = () => 2; values5.map(get => get()());
declare class callback6 {} function format6(value) { return () => value; } const values6 = [format6(callback6), format6(callback6)]; globalThis.callback6 = () => 2; values6.map(get => get()());
declare const callback7: () => number; function format7(value) { return () => value; } const values7 = [format7(callback7), format7(callback7)]; globalThis.callback7 = () => 2; values7.map(get => get()());
declare let callback8: () => number; function format8(value) { return () => value; } const values8 = [format8(callback8), format8(callback8)]; globalThis.callback8 = () => 2; values8.map(get => get()());
