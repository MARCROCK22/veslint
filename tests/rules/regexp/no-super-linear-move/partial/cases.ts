// Reported.
export const base = /a*b/;
export const whole = new RegExp(`^${base.source}$`);
export const a3 = /a*b/;
// Not reported.
export const b1 = /a*/;
