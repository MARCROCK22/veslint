// `this[expression]` can reach any field of the file.
class Dynamic { _dynamic = 1; use(key: string) { return (this as any)[key]; } }
class Unrelated { _unrelated = 1; use() { return this._unrelated; } }
