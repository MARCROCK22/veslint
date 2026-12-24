// Names and packages of the specifiers as regular expressions: "/…/" with its flags.
import { callMe, fake, inFileNot, onlyMe, safeInPackage } from 'fake-pkg';
import { callMe as otherCall, fake as otherFake } from 'other-pkg';
import { inTypes, neither, typed } from '@scope/pkg';
import { ambient } from 'ambient-one';
import { ambient as notAmbient } from 'not-ambient';
import { exactElsewhere, inFileElsewhere, safeElsewhere } from './other';
class SafeHere<T> extends Promise<T> {}
class UnsafeHere<T> extends Promise<T> {}
class Exact<T> extends Promise<T> {}
class LineTWO<T> extends Promise<T> {}
type SafeAlias = Promise<number>;
declare const here: SafeHere<void>;
declare const unsafeHere: UnsafeHere<void>;
declare const exactHere: Exact<void>;
declare const lineTwo: LineTWO<void>;
declare const alias: SafeAlias;
declare const like: PromiseLike<void>;
declare function safe(): Promise<void>;
declare function safeName(): Promise<void>;
declare function safety(): Promise<void>;
declare function exact(): Promise<void>;
declare function exactly(): Promise<void>;
declare function inFile(): Promise<void>;
declare const api: { inFileMember(): Promise<void>; safe(): Promise<void> };
here;
unsafeHere;
exactHere;
lineTwo;
alias;
like;
fake();
safeInPackage();
callMe();
onlyMe();
inFileNot();
otherCall();
otherFake();
typed();
inTypes();
neither();
ambient();
notAmbient();
safeElsewhere();
exactElsewhere();
inFileElsewhere();
safe();
safeName();
safe();
safety();
exact();
exactly();
inFile();
api.inFileMember();
api.safe();
