// unicorn/no-process-exit (81.0.2): `worker_threads` may be required with a template.
declare const process: { exit(code?: number): never };
declare function require(id: string): unknown;
process.exit(1);
require(`worker_threads`);
