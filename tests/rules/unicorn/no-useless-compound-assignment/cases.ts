declare let x: any, y: any, ñ: any;
declare function use(...all: unknown[]): void;
x += 0;
x -= 0;
x *= 1;
x /= 1;
x **= 1;
x += 0x0;
x += 0.0;
x *= 1e0;
x *= 1_0;
x += 1;
x *= 0;
x %= 1;
x |= 0;
x += -0;
x += 0n;
x += '0';
x += (0);
x.y += 0;
(x) += 0;
(x as number) += 0;
/* before */ x += 0; /* after */
x /* inside */ += 0;
x += 0 /* trailing */;
use(x += 0);
use((x) += 0, (/* kept */ x) += 0, x /* gone */ += 0);
use((x += 0), y);
(x += 0);
(x += 0)();
(x += 0)`a`;
delete (x += 0);
new (x += 0)();
if (y) x += 0;
if (y) { x += 0; }
for (; y; x += 0) x += 0;
switch (y) {
  case 1: x += 0;
  case 2: { x += 0 }
  default:
    x += 0;
}
label: x += 0;
class K {
  static {
    x += 0;
  }
  z = (x += 0);
}
y = 1
ñ += 0
;[1].forEach(use)
ñ += 0; ñ -= 0;
ñ.x /= 1
(y)
const arrow = () => (x += 0);
const plain = () => x += 0;
function directive() {
  x += 0;
  'use strict';
}
x += 0
