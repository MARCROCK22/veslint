import { list } from './users';

export interface ClientOptions {
	users: typeof list;
}
export function createClient(options?: ClientOptions) {
	return options;
}
export class Client {}
