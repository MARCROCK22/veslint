/* eslint unicorn/consistent-boolean-name: [2, {ignore: [undefined]}], import-x/consistent-type-specifier-style: [2, "prefer-inline", undefined] */
// `new RegExp(undefined, 'u')` is in every name.
import type { Shape } from './undefined-options';

export const nullable: boolean = true;
export const shapes: Shape[] = [];
