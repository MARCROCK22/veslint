declare const a: any;
for (const x of a) continue;
for (const x in a) { continue }
while (a) { if (a) { continue; } }
do continue; while (a);
outer: for (;;) { for (;;) { continue outer; } }
outer2: for (;;) { while (a) continue /* c */ outer2 /* d */; }
for (;;) { switch (a) { case 1: continue; default: break; } }
class Local { static { for (;;) continue; } method() { for (;;) continue } }
namespace Space { for (;;) { continue; } }
export {};
