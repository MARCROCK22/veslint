// `from: "package"`: the name TypeScript gives a file it resolved in a package is that of the package.json
// it resolved it with, which may be one of a folder of the package; a file it did not resolve (one of a
// `/// <reference path>`) has the name of the closest package.json.
import { bareTask } from '@scope/bare';
import { outerTask, relativeTask } from 'outer';
import { deepInOuter, deepInOwn } from 'outer/deep';
import { fileInOuter, fileInOwn } from 'outer/file';
import { inOuter, inOwn, relativeInOuter, relativeInOwn } from 'outer/nested';

declare function referenced(): OuterReferenced<number>;
declare function nestedReferencedInOuter(): NestedReferencedInOuter<number>;
declare function nestedReferencedInOwn(): NestedReferencedInOwn<number>;

function promises() {
  outerTask();
  relativeTask();
  referenced();
  inOuter();
  inOwn();
  relativeInOuter();
  relativeInOwn();
  nestedReferencedInOuter();
  nestedReferencedInOwn();
  deepInOuter();
  deepInOwn();
  fileInOuter();
  fileInOwn();
  bareTask();
}
export { promises };
