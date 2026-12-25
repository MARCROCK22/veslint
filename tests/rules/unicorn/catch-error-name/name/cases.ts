declare const promise: Promise<number>;
declare const log: (...values: unknown[]) => void;
export {};

try {} catch (error) { log(error); }
try {} catch (exception) { log(exception); }
try {} catch (ioException) { log(ioException); }
try {} catch (exception_) { log(exception_); }
try {} catch (err: unknown) { const exception = 1; log(err, exception); }
promise.catch(error => log(error));
promise.then(log, error => log({ error }));
