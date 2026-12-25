import fs from 'node:fs';
import { readFileSync, readFile as read, 'readFile' as quoted } from 'node:fs';
import * as promises from 'fs/promises';
import { readFile } from './own.js';

declare const file: string;
declare const encoding: 'utf8';
declare const any: any;
const options = { encoding: null };
const shared = { encoding: 'utf8' } as const;
const nothing = undefined;

JSON.parse(fs.readFileSync(file));
JSON.parse(fs.readFileSync((file)));
JSON.parse(fs.readFileSync(file,));
JSON.parse(fs.readFileSync((file) /* a */,));
JSON.parse(fs['readFileSync'](file));
JSON.parse(readFileSync(file));
JSON.parse(quoted(file));
JSON.parse(await promises.readFile(file));
JSON.parse(await read(file));
JSON.parse(await readFile(file));
JSON.parse(await await fs.promises.readFile(file));
JSON.parse(any.readFile(file));

JSON.parse(fs.readFileSync(file, 'utf8'));
JSON.parse(fs.readFileSync(file, null));
JSON.parse(fs.readFileSync(file, undefined));
JSON.parse(fs.readFileSync(file, nothing));
JSON.parse(fs.readFileSync(file, { encoding: null }));
JSON.parse(fs.readFileSync(file, { encoding: undefined }));
JSON.parse(fs.readFileSync(file, { /* a */ encoding: null }));
JSON.parse(fs.readFileSync(file, options));
JSON.parse(fs.readFileSync(file, { encoding: null, flag: 'r' }));
JSON.parse(fs.readFileSync(file, {}));
JSON.parse(fs.readFileSync(file, encoding));
JSON.parse(fs.readFileSync(file, 'latin1'));

// Not a call that reads
JSON.parse(fs?.readFileSync(file));
JSON.parse(fs.readFileSync?.(file));
JSON.parse(fs.readFileSync());
JSON.parse(fs.readFileSync(file, null, 1 as never));
JSON.parse(fs.readFileSync(...([file] as [string])));
JSON.parse(fs.writeFileSync(file, ''));
JSON.parse(String(fs.readFileSync(file)));
JSON.parse(fs.readFileSync(file) as never);
JSON.parse(fs.readFileSync(file), () => {});
JSON?.parse(fs.readFileSync(file));
JSON.parse(file);

export async function variables() {
  const once = fs.readFileSync(file);
  JSON.parse(once);

  const twice = fs.readFileSync(file);
  JSON.parse(twice);
  console.log(twice);

  let first = fs.readFileSync(file);
  const second = first;
  JSON.parse(second);

  const promise = promises.readFile(file);
  JSON.parse(await promise);

  let later;
  later = fs.readFileSync(file);
  JSON.parse(later);

  const { buffer } = { buffer: fs.readFileSync(file) };
  JSON.parse(buffer);
}

export function accessors() {
  const accessor = { encoding: null };
  Object.defineProperty(accessor, 'encoding', { get: () => 'utf8' });
  JSON.parse(fs.readFileSync(file, accessor));

  const plain = { encoding: null };
  Object.defineProperty(plain, 'encoding', { value: null });
  JSON.parse(fs.readFileSync(file, plain));

  const all = { encoding: null };
  Object.defineProperties(all, { encoding: { set() {} } });
  JSON.parse(fs.readFileSync(file, all));

  const original = { encoding: null };
  const copy = original;
  Object.defineProperty(copy, 'encoding', { get: () => 'utf8' });
  JSON.parse(fs.readFileSync(file, original));
}

export function parameter(buffer = fs.readFileSync(file)) {
  return JSON.parse(buffer);
}
export { shared };
