import Counter, { named } from './components/Counter.vue';
import Panel from './components/Panel.svelte';
import * as api from './api';
import type { User } from './types';
import { type Role, Level } from './types';
import fetchUser from './api/user';
import { createClient, missing } from './api';
import legacy from './legacy.js';
import { old } from './old';
import * as barrel from './barrel';
import './side';

const level = Level.High;
console.log(api.fetchUser, api.missing, api.users.list, api.users.missing, level, missing, barrel.a);

export function start(user: User, role: Role) {
	return [Counter, named, Panel, fetchUser, createClient(), legacy, old(), user, role];
}
export const unusedInApp = 1;
export type UnusedType = string;
export interface UnusedInterface {}
export enum UnusedEnum { A }
export const { deep: { inside }, ...others } = { deep: { inside: 1 }, other: 2 };
export const [first, [nested]] = [1, [2]];
