declare const x: any;

export class A { isMounted: any; m() { this.isMounted(); x(() => this.isMounted?.()); x.isMounted(); } f = () => this.isMounted(); }
export const B = { m() { if (this.isMounted()) return; }, n: function () { this['isMounted'](); } };
export function c() { return this.isMounted(); }
