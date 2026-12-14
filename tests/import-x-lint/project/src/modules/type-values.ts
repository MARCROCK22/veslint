import * as types from '../types';
import * as only from './types-only';
import * as barrel from '../barrel';
import { Space } from './c';

export const bad = [types.User, types.Level, types.NotUsed, only.Only, only.User, barrel.Shape, barrel.shared];
export type Good = types.User | only.Only | barrel.Shape | Space.T;
export class Impl implements types.User, types.Absent {
	name = '';
}
const { Level, User } = types as typeof types & Record<string, unknown>;
const { Role } = types;
export { Level, User, Role };
