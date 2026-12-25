declare const flag: boolean;
declare const object: { value: boolean };
export function read(enabled: boolean, optional?: boolean) {
	const list = [!!enabled, !!optional, !!object.value, !!flag, !!(enabled || true), !!(optional ?? true)];
	return !!enabled;
}
export async function wait(promise: Promise<boolean>) {
	return !!(await promise);
}
export const reported = [Boolean(flag), !!(typeof flag === 'boolean')];
