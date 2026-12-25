declare const process: { exit(code?: number): never };
process.exit(1);
import 'node:worker_threads';
