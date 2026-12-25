export class SafeElsewhere<T> extends Promise<T> {}
export class Exact<T> extends Promise<T> {}
export class LineTWO<T> extends Promise<T> {}
export declare function safeElsewhere(): SafeElsewhere<void>;
export declare function exactElsewhere(): Exact<void>;
export declare function inFileElsewhere(): Promise<void>;
