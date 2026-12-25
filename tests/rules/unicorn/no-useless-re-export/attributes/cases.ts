export * from './a' with { type: 'json', mode: 'b' };
export { near } from './a' with { mode: 'b', 'type': 'json' };
export { near2 } from './a' with { type: 'json' };
export { near3 } from './a';
export * from './a' with { "mode": "b", type: "json" };
