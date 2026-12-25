declare const x: number;
declare const list: number[];
for (const a of list) {
  for (const b of list) {
    if (b) break;
    if (a) continue;
  }
  break;
}
while (x) {
  switch (x) {
    case 1:
      break;
    case 2:
      continue;
    default: {
      break;
    }
  }
}
switch (x) {
  case 1:
    for (;;) break;
    while (x) { switch (x) { case 1: break; } }
}
do {
  for (const key in { x }) {
    break;
  }
} while (x);
outer: for (const a of list) {
  for (const b of list) {
    if (b) break outer;
    if (a) continue outer;
    inner: for (;;) break inner;
  }
}
for (const a of list) {
  list.forEach((b) => {
    for (;;) break;
  });
  const fn = function () {
    while (x) break;
  };
  class K {
    static {
      for (;;) { break; }
    }
    m() {
      for (;;) { break; }
    }
    p = () => { for (;;) { break; } };
  }
}
for (;;) for (;;) for (;;) break; /* ñ 😀 */ for (;;) while (x) break;
block: { for (;;) break block; }
