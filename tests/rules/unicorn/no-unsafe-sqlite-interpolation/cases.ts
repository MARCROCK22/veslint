import sqlite, { DatabaseSync, DatabaseSync as Database, default as named, 'DatabaseSync' as Quoted, StatementSync } from 'node:sqlite';
import * as all from 'node:sqlite';
import type { DatabaseSync as OnlyType } from 'node:sqlite';
import { DatabaseSync as Unprefixed } from 'sqlite';

declare const id: string;
declare function sql(strings: TemplateStringsArray, ...values: unknown[]): string;
const database = new DatabaseSync(':memory:');
const copy = database;
const Class = DatabaseSync;
const module = all;
const query = `SELECT ${id}`;
const again = query;
const fixed = `SELECT 1`;
let mutable = `SELECT ${id}`;
const { nested } = { nested: `SELECT ${id}` };

database.exec(`SELECT ${id}`);
database.prepare(`SELECT ${id}`);
database.prepare(sql`SELECT 1`);
database.prepare((`SELECT ${id}` as string)!);
database['exec'](`SELECT ${id}`);
database[`prepare`](`SELECT ${id}`);
database?.exec(`SELECT ${id}`);
database.exec?.(`SELECT ${id}`);
(database as any).exec(`SELECT ${id}`);
(database.exec as any)(`SELECT ${id}`);
database.exec(query);
database.exec(again);
copy.exec(`SELECT ${id}`);
new DatabaseSync('a').exec(`SELECT ${id}`);
new Database('a').exec(`SELECT ${id}`);
new Quoted('a').exec(`SELECT ${id}`);
new Class('a').exec(`SELECT ${id}`);
new sqlite.DatabaseSync('a').exec(`SELECT ${id}`);
new named.DatabaseSync('a').exec(`SELECT ${id}`);
new all.DatabaseSync('a').exec(`SELECT ${id}`);
new all['DatabaseSync']('a').exec(`SELECT ${id}`);
new module.DatabaseSync('a').exec(`SELECT ${id}`);
new (DatabaseSync as any)('a').exec(`SELECT ${id}`);

database.exec(`SELECT 1`);
database.exec('SELECT ' + id);
database.exec(fixed);
database.exec(mutable);
database.exec(nested);
database.exec();
database.exec(...[query]);
database.close(`${id}`);
database.prepare('SELECT 1').all(`${id}`);
new StatementSync('a').exec(`SELECT ${id}`);
new Unprefixed('a').exec(`SELECT ${id}`);
new all.StatementSync('a').exec(`SELECT ${id}`);
new all.default.DatabaseSync('a').exec(`SELECT ${id}`);
DatabaseSync('a').exec(`SELECT ${id}`);

export function scopes(database: OnlyType) {
  database.exec(`SELECT ${id}`);
  {
    type query = string;
    const other: query = 'a';
    copy.exec(query, other);
  }
  const self = self.exec(`${id}`);
  for (const looped of [new DatabaseSync('a')]) {
    looped.exec(`SELECT ${id}`);
  }
}
