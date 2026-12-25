declare const promise: Promise<number>;
declare const log: (...values: unknown[]) => void;
export {};

try {} catch (e) { log(e); }
try {} catch (e_) { log(e_); }
try {} catch (ee) { log(ee); }
try {} catch (ignored) { log(ignored); }
try {} catch (stateful) { log(stateful); }
try {} catch (stateful) { log(stateful); }
promise.catch(ignoreMe => log(ignoreMe));
promise.catch(err => log(err));
