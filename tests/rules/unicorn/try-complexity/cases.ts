/* Comments and Unicode: ñ 😀 */
declare const a: any, b: any, c: any;
let d: any;
try { d = 'ñ 😀'; } catch { if (a) {} } finally { if (b) {} }
try { if (a) {} } catch {}
try { d ||= a; d &&= b; d ??= c; d += 1; } catch {}
try { a?.b; a?.(); a?.b.c?.d(); (a?.b)!.c; } catch {}
try { a && b || c ?? d; } catch {}
try { a ? b : c; } catch {}
try { for (;;) { while (a) { do {} while (b); } } for (const x in a) {} for (const x of a) {} } catch {}
try { switch (a) { case 1: case 2: break; default: } } catch {}
try { const { x = 1, y: [z = 2] } = a; } catch {}
try { try { if (a) {} } catch {} } catch {}
try { try { a; } catch (error) { if (error) {} } } finally {}
try { const f = () => { if (a) {} }; function g(x = 1) { return x ? 1 : 2; } } catch {}
try { [1].map(x => { try { if (x) {} } catch {} }); } catch {}
try { class A { x = a ? 1 : 2; static y = a ? 1 : 2; [a ? 'k' : 'l'] = 1; static { if (a) {} } accessor z = a || b; static accessor w = a || b; method(x = 1) {} } } catch {}
class Out { x = (() => { try { if (a) {} } catch {} return 1; })(); static { try { a || b; } catch {} } }
async function f() { try { for await (const x of a) {} await using y = a ?? null; } catch {} }
f(); new Out();
if (a) { try { a; } catch {} }
export {};
