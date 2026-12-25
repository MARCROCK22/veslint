import fs, { readFileSync } from 'node:fs';

declare const file: string;
const shared = { encoding: 'utf8' } as const;
const name = 'UTF-8';

JSON.parse(fs.readFileSync(file, 'utf8'));
JSON.parse(readFileSync(file, 'utf-8'));
JSON.parse(readFileSync(file, 'UTF8' as never));
JSON.parse(readFileSync(file, `utf8`,));
JSON.parse(readFileSync(file, ('utf8')));
JSON.parse(readFileSync(file, /* a */ 'utf8'));
JSON.parse(readFileSync(file, 'utf8' /* b */));
JSON.parse(readFileSync(file, // c
  'utf8'));
JSON.parse(readFileSync(file, name as never));
JSON.parse(readFileSync(file, { encoding: 'utf8' }));
JSON.parse(readFileSync(file, { 'encoding': 'utf-8' }));
JSON.parse(readFileSync(file, { ['encoding']: 'utf8' }));
JSON.parse(readFileSync(file, { encoding: name as never }));
JSON.parse(readFileSync(file, { encoding: 'utf8', flag: 'r' }));
JSON.parse(readFileSync(file, { ...shared }));
JSON.parse(readFileSync(file, shared));
JSON.parse(readFileSync(file, 'utf16le'));
JSON.parse(readFileSync(file, 'utf8 ' as never));
JSON.parse(readFileSync(file, null));
JSON.parse(readFileSync(file));

export function accessors() {
  const accessor = { encoding: 'utf8' };
  Object.defineProperty(accessor, 'encoding', { get: () => 'latin1' });
  JSON.parse(readFileSync(file, accessor as never));
  const once = readFileSync(file, 'utf8');
  return JSON.parse(once);
}
