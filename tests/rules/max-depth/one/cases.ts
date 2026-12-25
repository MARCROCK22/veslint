declare const a: any, b: any, c: any;
function deep() {
  if (a) {
    for (const x of a) {
      while (b) {
        switch (x) {
          case 1:
            try {
              do { b(); } while (c);
            } catch {
              if (b) c();
            } finally {
              for (;;) for (const k in b) c();
            }
        }
      }
    }
  }
}
function chain() {
  if (a) b();
  else if (b) c();
  else if (c) {
    if (a) b();
    else if (b) c();
    else if (c) a();
    else { if (a) b(); }
  } else { if (b) c(); }
}
if (a) {
  if (b) {
    const inner = () => {
      if (a) { if (b) { if (c) a(); } }
    };
    if (c) a();
  }
  class Local {
    x = () => { while (a) if (b) c(); };
    static {
      if (a) if (b) { for (;;) {} }
    }
    method() { try { if (a) b(); } finally { } }
    get value() { switch (a) { default: if (b) c(); } return 1; }
  }
}
namespace Space {
  if (a) if (b) if (c) a();
  export function inside(): void { if (a) { { if (b) { label: for (;;) break label; } } } }
}
async function waits() {
  for await (const x of a) { await using y = x; if (y) if (x) b(); }
}
export {};
