// Empty lines between the groups, in alphabetical order.
import fs from 'fs';
import b from 'b';

import a from 'A';
import c from 'c/d';
import c1 from 'c';

import e from '../e'; // comment

import d from '../d';
import f from './f';
import type { G } from 'g';
import type { H } from './h';
export { a, b, c, c1, d, e, f, fs };
export type { G, H };
