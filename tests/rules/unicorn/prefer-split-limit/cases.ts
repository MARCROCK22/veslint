declare const text: string;
declare const maybe: string | undefined;
declare const index: number;
declare function use(...all: unknown[]): void;
const separator = ',';
const constant = 2;

use(text.split(',')[0], text.split(',')[3], text.split(/ñ😀/)[1]);
use(text.split(',').at(0), text.split(',').at(1 + 1), text.split(',')?.at(0));
use(text.split(',',)[constant]);
use((text.split(','))[0], maybe?.split(',')[0], (maybe?.split(','))![0], (maybe?.split(','))?.[1]);
use(text.split((','))[0], text.split(',' /* keep */)[0]);
use(text.split(`a`)[0]);
const [a, , b] = text.split(',');
const [c = 'x'] = (text.split(','));
let d: string, e: string;
[d, e] = text.split(',');
for (const [first] = text.split(','); first; ) use(first);
use(a, b, c, d, e);

// Not reported.
use(text.split(','), text.split(',', 1)[0], text.split()[0]);
use(text.split('')[0], text.split(separator)[0], text.split(``)[0]);
use(text.split(',')[-1], text.split(',')[index], text.split(',')[0.5], text.split(',')[4294967294]);
use(text.split(',').at(-1), text.split(',').at(), text.split(',').length);
use(text.split(',')['0' as never]);
use(text['split'](',')[0]);
text.split(',')[0] = 'a';
text.split(',')[0]++;
delete text.split(',')[0];
const [] = text.split(',');
const [f, ...rest] = text.split(',');
const { 0: g } = text.split(',');
const h = ([d] = text.split(','));
use(f, rest, g, h);
