declare const flag: boolean;
declare const other: boolean;
declare const data: { a?: number } | undefined;
declare const nullable: { b: number } | null | undefined;
declare function read(value?: unknown): boolean;

export const ternaries = [
  { ...(flag ? { a: 1 } : {}) },
  { ...(flag ? {} : { a: 1 }) },
  { ...(!flag ? {} : { a: 1 }) },
  { ...(!(flag || other) ? {} : { a: 1 }) },
  { ...(flag || other ? { a: 'ñ 😀' } : {}) },
  { ...(flag && other ? { a: 1 } : undefined) },
  { ...(flag ?? other ? { a: 1 } : null) },
  { ...(typeof data === 'object' ? data : {}) },
  { ...(typeof data === 'object' ? {} : data) },
  { ...(flag ? other ? { a: 1 } : { b: 2 } : {}) },
  { ...(flag ? (other ? { a: 1 } : { b: 2 }) : {}) },
  { ...(flag ? data! : {}) },
  { ...(flag ? data as object : {}) },
  { ...((flag as boolean) ? {} : <object>data) },
  { ...(flag as boolean ? {} : data) },
  { ...(data ? data : {}) },
  { ...(!data ? {} : data) },
  { ...(nullable != null ? nullable : {}) },
  { ...(nullable == null ? undefined : nullable) },
  { ...(nullable === null || nullable === undefined ? {} : nullable) },
  { ...(nullable === null ? {} : nullable) },
  { ...(nullable == null ? nullable : {}) },
  { ...(flag ? {} : {}) },
  { ...(flag ? null : undefined) },
  { ...(flag ? { a: 1 } : { b: 1 }) },
  { ...(flag ? /* lost */ { a: 1 } : {}) },
  { ...((flag /* kept */) ? { a: /* kept */ 1 } : {}) },
  { ...(flag ? { a: 1 } : { /* lost */ }) },
  { ...(flag ? {} : (read(), data)) },
  { a: { ...(flag ? { a: 1 } : {}) }, ...flag ? { b: 1 } : {} },
];
export const logicals = [
  { ...(flag && { a: 1 }) },
  { ...(!!flag && { a: 1 }) },
  { ...(Boolean(flag) && { a: 1 }) },
  { ...(Boolean(flag || other) && { a: 1 }) },
  { ...(!!(flag ?? other) && !!read() && Boolean(other) && { a: 1 }) },
  { ...(flag && (!!other && { a: 1 })) },
  { ...((flag && !!other) && { a: 1 }) },
  { ...(!!flag && !!other) },
  { ...(!!!flag && { a: 1 }) },
  { ...(!!/* lost */ flag && { a: 1 }) },
  { ...(!!(/* kept */ flag) && { a: 1 }) },
  { ...(Boolean(...[flag]) && { a: 1 }) },
  { ...(Boolean?.(flag) && { a: 1 }) },
  { ...(Boolean<boolean>(flag as boolean) && { a: 1 }) },
  { ...(!!flag || { a: 1 }) },
  { ...(data ?? {}) },
  { ...(data || {}) },
];
export const elsewhere = [...(flag ? [1] : []), ...(!!flag && [1])];
read(...(flag ? [1] : []));
export const shadowed = (Boolean: (value: boolean) => boolean, undefined: { a: number }) => ({
  ...(Boolean(flag) && { a: 1 }),
  ...(flag ? { b: 1 } : undefined),
});
export const more = [
  { ...(flag && other && { a: 1 }) },
  { ...(flag && data) },
  { ...((read(), flag) && data) },
  { ...(data && data) },
  { ...(nullable != null && nullable) },
  { ...(nullable == null && nullable) },
  { ...(nullable !== undefined && nullable !== null && nullable) },
  { ...(flag && {}) },
  { ...(flag && undefined) },
  { ...(flag && (data as object)) },
  { ...(flag && data as object) },
  { ...((flag as boolean) && data!) },
  { ...(flag && /* lost */ data) },
  { ...(read(/* kept */) && data) },
  { ...((flag ? other : read()) && data) },
];
