export interface User {
	name: string;
}
export type Role = 'admin' | 'user';
export enum Level {
	Low,
	High,
}
export type { User as Person };
export type NotUsed = number;
