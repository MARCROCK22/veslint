export declare function writable<T>(value: T): { subscribe(run: (value: T) => void): () => void; set(value: T): void };
