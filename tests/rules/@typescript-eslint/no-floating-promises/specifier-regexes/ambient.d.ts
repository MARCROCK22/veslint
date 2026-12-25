declare module 'ambient-one' {
  export class AmbientTask<T> extends Promise<T> {}
  export function ambient(): AmbientTask<void>;
}
declare module 'not-ambient' {
  export class AmbientTask<T> extends Promise<T> {}
  export function ambient(): AmbientTask<void>;
}
