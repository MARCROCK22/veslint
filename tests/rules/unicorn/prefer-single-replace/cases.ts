declare const text: string;
declare function read(): string;
export const all = [
  text.replaceAll('a', 'x').replaceAll('b', 'x'),
  text.replace(/a/g, 'ñ 😀').replaceAll('b', 'ñ 😀').replace(/c/gm, `ñ 😀`),
  text.replaceAll('a', '').replaceAll('a', ''),
  text.replaceAll('^', '-').replaceAll('$', '-'),
  text.replaceAll('$', '-').replaceAll('^', '-').replaceAll(']', '-').replaceAll('\\', '-'),
  text.replaceAll('-', ' ').replaceAll('a', ' ').replaceAll('z', ' '),
  text.replaceAll('a', ' ').replaceAll('-', ' ').replaceAll('z', ' '),
  text.replaceAll('a', ' ').replaceAll('-', ' '),
  text.replaceAll('\n', ' ').replaceAll('\r', ' ').replaceAll('\t', ' ').replaceAll('\f', ' ').replaceAll('\v', ' '),
  text.replaceAll('\u2028', ' ').replaceAll('\u2029', ' ').replaceAll('\0', ' ').replaceAll('\x1b', ' ').replaceAll('\x7f', ' '),
  text.replaceAll('ñ', 'n').replaceAll('é', 'n'),
  text.replaceAll(/\n/g, ' ').replaceAll(/[a]/g, ' ').replaceAll(/\//g, ' ').replaceAll(/\./gs, ' ').replaceAll(/\cA/g, ' '),
  text.replaceAll('/', '|').replaceAll('"', '|').replaceAll("'", '|'),
  text.replaceAll('a', '$&').replaceAll('b', '$&'),
  text.replaceAll('a', '$1').replaceAll('b', '$1'),
  read().trim().replaceAll('a', 'x').replaceAll('b', 'x').trim(),
  (text + 'a').replaceAll('a', 'x').replaceAll('b', 'x'),
  (text as string).replaceAll('a', 'x').replaceAll('b', ('x')),
  text!.replaceAll('a', 'x').replaceAll('b', 'x').replaceAll('c', 'y').replaceAll('d', 'y'),
  text.replaceAll('a', 'x')
    .replaceAll('b', 'x'),
  text?.replaceAll('a', 'x').replaceAll('b', 'x'),
  text.replaceAll('\ud83d', 'x').replaceAll(/\udc00/g, 'x'),
  // Comments.
  text /* one */ .replaceAll('a', 'x').replaceAll('b', 'x'),
  text.replaceAll('a', /* one */ 'x').replaceAll('b', 'x'),
  text.replaceAll('a', 'x').replaceAll('b', /* one */ 'x'),
  text.replaceAll('a', 'x').replaceAll('b', (/* one */ 'x')),
  (/* one */ text).replaceAll('a', 'x').replaceAll('b', 'x') /* two */,
  // Not reported.
  text.replaceAll('a', 'x'), text.replace('a', 'x').replace('b', 'x'), text.replaceAll('a', 'x').replaceAll('b', 'y'),
  text.replaceAll('a', 'b').replaceAll('b', 'b'), text.replaceAll('aa', 'x').replaceAll('b', 'x'), text.replaceAll('', 'x').replaceAll('b', 'x'),
  text.replaceAll('😀', 'x').replaceAll('b', 'x'), text.replaceAll(/a/gi, 'x').replaceAll('b', 'x'), text.replaceAll(/a/gu, 'x').replaceAll('b', 'x'),
  text.replace(/a/, 'x').replace(/b/, 'x'), text.replaceAll(/[^a]/g, 'x').replaceAll('b', 'x'), text.replaceAll(/a|b/g, 'x').replaceAll('c', 'x'),
  text.replaceAll('a', '$`').replaceAll('b', '$`'), text.replaceAll('a', "$'").replaceAll('b', "$'"), text.replaceAll('a', '$&').replaceAll('a', '$&'),
  text.replaceAll('a', read()).replaceAll('b', read()), text.replaceAll('a', 'x')?.replaceAll('b', 'x'), text.replaceAll('a', 'x').replaceAll?.('b', 'x'),
  text.replaceAll('a', 'x')['replaceAll']('b', 'x'), text.replaceAll('a', 'x')!.replaceAll('b', 'x'), (text.replaceAll('a', 'x')).replaceAll('b', 'x'),
];
export function keywords() {
  if (text) return(read()).replaceAll('a', 'x').replaceAll('b', 'x');
  return typeof(read()).replaceAll('a', 'x').replaceAll('b', 'x');
}
