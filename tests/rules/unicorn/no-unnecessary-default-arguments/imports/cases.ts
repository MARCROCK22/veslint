import {run1} from "./callee.js";
import {run2} from "./callee.js";
import {run4} from "./callee.js";
import {run5} from "./callee.js";
import {run6} from "./callee.js";
import {run7} from "./callee.js";
import {run8} from "./callee.js";
import {run9} from "./callee.js";
import {run10} from "./callee.js";
import {run11} from "./callee.js";
import {run12} from "./callee.js";
import {run13} from "./callee.js";
import {run15} from "./callee.js";
import {run17} from "./callee.js";
import {run19} from "./callee.js";
import {run21} from "./callee.js";
import {run23} from "./callee.js";
import {run25} from "./callee.js";
import {run27} from "./callee.js";
import {run29} from "./callee.js";
import {run31} from "./callee.js";
import {run33} from "./callee.js";
import {run35} from "./callee.js";
import {run37} from "./callee.js";
import {run39} from "./callee.js";
import {run41} from "./callee.js";
import {run43} from "./callee.js";
import {run45} from "./callee.js";
import run46 from "./default46.js";
import {run48} from "./callee.js";
import {run50} from "./callee.js";
import {run51} from "./callee.js";
import {run52} from "./callee.js";
import {run55} from "./callee.js";
import {run56} from "./callee.js";
import {run57} from "./callee.js";
import {run58} from "./callee.js";
import {run59} from "./callee.js";
import {run60} from "./callee.js";
import {run61} from "./callee.js";
import {run62} from "./callee.js";
import {run63} from "./callee.js";
import {run64} from "./declaration.js";
import {run65} from "./missing.js";
import {run66} from "./callee.js";
import {run67} from "./callee.js";
import {run68} from "./callee.js";
import {run69} from "./callee.js";
import {run70} from "./callee.js";
import {run71} from "./callee.js";
import {run72} from "./callee.js";
import {run73} from "./callee.js";
import {run74} from "./callee.js";
import {run75} from "./callee.js";
import {run76} from "./callee.js";
import {run77} from "./callee.js";
import {run78} from "./callee.js";
import {run79} from "./callee.js";
import {run80} from "./callee.js";
import {run81} from "./callee.js";
import {run82} from "./callee.js";
import {run83} from "./callee.js";
import run84 from "./default84.js";
import run85 from "./default85.js";
import {run86 as execute86} from "./callee.js";
import {run87} from "./reexport.js";
import {run88} from "./callee.js";
import {run89} from "./callee.js";
import {run90} from "./callee.js";
import {run91} from "./callee.js";
import {run92} from "./callee.js";
import {run93} from "./callee.js";
import {run94} from "./callee.js";
import run95 from "./default95.js";
import {run96} from "./callee.js";
import {run97} from "./callee.js";
import {run98} from "./star.js";
import {run99} from "./callee.js";
import {run100} from "./callee.js";
import {run101} from "./callee.js";
import {run102} from "./callee.js";
import run103 from "./default103.js";
import {run104} from "./callee.js";
import {run105} from "./callee.js";
import {run107} from "./callee.js";
import {run109} from "./callee.js";
import run110 from "./default110.js";
import {run112} from "./callee.js";
import run113 from "./default113.js";
import run114 from "./default114.js";
import run115 from "./default115.js";
import run116 from "./default116.js";
import run117 from "./default117.js";
import run118 from "./default118.js";
import run119 from "./default119.js";
import run120 from "./default120.js";
import {run138} from "./callee.js";
{ run1({flag: true}, {flag: false}, 1); }
{ run2<number>({value: false, dense: false}); run2({value: true, dense: false}); }
{ interface Base3<Value> {value?: Value | boolean}
interface Options3<Child> extends Base3<Child> {dense?: boolean}
function run3<Entry>({value: selected = true, dense = false}: Options3<Entry>) {}
run3({value: true, dense: false}); }
{ run4({value: true, dense: false}); }
{ run5(true); }
{ run6(true); }
{ run7(true); }
{ run8(true); }
{ run9(true); }
{ run10(true); }
{ run11<boolean>(true); }
{ run12({value: true}); }
{ run13({value: true}); }
{ function run14<T extends {value?: boolean}>({value = true}: T) {} run14({value: true}); }
{ run15({value: true}); }
{ function run16<T>({value = true}: T & {value?: boolean}) {} run16({value: true}); }
{ run17({value: true}); }
{ type Options18<T> = T & {value?: boolean}; function run18<T>({value = true}: Options18<T>) {} run18({value: true}); }
{ run19({value: true}); }
{ type Options20<T> = {[key: string]: T} & {value?: boolean}; function run20<T>({value = true}: Options20<T>) {} run20({value: true}); }
{ run21({value: true}); }
{ interface Options22<T> {[key: string]: T | boolean | undefined; value?: boolean} function run22<T>({value = true}: Options22<T>) {} run22({value: true}); }
{ run23({value: true}); }
{ type Options24<T> = {[Key in keyof T]?: boolean}; function run24<T extends {value?: unknown}>({value = true}: Options24<T>) {} run24({value: true}); }
{ run25({value: true}); }
{ function run26<T>({value = true} = {} as {value?: T | boolean}) {} run26({value: true}); }
{ run27({value: true}); }
{ function run28<T>({value = true} = {}) {} run28({value: true}); }
{ run29({value: true}); }
{ function run30<T>({value = true}: {value?: boolean} = {}) {} run30({value: true}); }
{ run31({value: true}); }
{ function run32<T>({value = true}: {value?: typeof other32 | boolean}, other32?: T) {} run32({value: true}); }
{ run33({value: true}); }
{ function run34<T>({value = true as typeof other34}, other34?: T) {} run34({value: true}); }
{ run35({value: true}); }
{ function run36<T>({value = true} = {} as {value?: typeof other36}, other36?: T) {} run36({value: true}); }
{ run37({value: true}); }
{ function run38<T>(value = true as typeof other38, other38?: T) {} run38(true); }
{ run39(true); }
{ const run40: <T>(value?: T) => T = <U>(value: any = true) => value; run40(true); }
{ run41(true); }
{ type Callable42 = <T>(value?: T) => T; const run42: Callable42 = <U>(value: any = true) => value; run42(true); }
{ run43(true); }
{ const run44 = (<U>(value: any = true) => value) as <T>(value?: T) => T; run44(true); }
{ run45(true); }
{ run46(true); }
{ type Options47<T> = T extends unknown ? T & {value?: boolean} : never; function run47<T extends {value?: unknown}>({value = true}: Options47<T>) {} run47({value: true}); }
{ run48({value: true}); }
{ type Options49<T> = T extends unknown ? {[Key in keyof T]?: boolean} : never; function run49<T extends {value?: unknown}>({value = true}: Options49<T>) {} run49({value: true}); }
{ run50({value: true}); }
{ (run51 as <T>(value?: T) => T)(true); }
{ (run52 as <T>(options: {value?: T}) => T)({value: true}); }
{ function run53(value = true) {} (run53 as (value: boolean) => void)(true); }
{ function run54<T extends {value?: boolean}>(seed: T, {value = true} = seed): T { return seed; } run54({}, {value: true}); }
{ run55({}, {value: true}); }
{ run56(true); }
{ run57(true); }
{ run58(true); }
{ run59(true); }
{ run60(true); }
{ run61(true); }
{ run62(true); }
{ run63(true); }
{ run64(true); }
{ run65(true); }
{ const alias66 = run66; alias66(true); }
{ run67(false); }
{ run68({...other68, value: true}); }
{ run69({value: true}); }
{ run70({value: true}); }
{ run71({1: true}); }
{ run72({constructor: true}); }
{ run73({"__proto__": true}); }
{ run74(0); }
{ function outer75(run75: (value: boolean) => void) { run75(true); } }
{ run76(true); }
{ const value = false as true; run77(value); }
{ run78(true); }
{ run79(true); }
{ run80(true); }
{ run81(true); }
{ run82(true); }
{ run83(true); }
{ run84(true); }
{ run85(true); }
{ execute86(true); }
{ run87(true); }
{ run88("px", -0, -1_000n); }
{ run89(null, false, 16); }
{ run90("px", "line\n", 2); }
{ run91({1: true}); }
{ run92({value: true}); }
{ run93({unit: "px", other93: 2}); }
{ run94(true /* keep */); }
{ run95(true); }
{ run96(false); }
{ run97?.(false, true); }
{ run98(false); run98(true); run98(false); }
{ run99({value: true}, ...other99); }
{ run100(true); }
{ run101(true); }
{ run102(true); }
{ run103(true); }
{ run104(true, 1); }
{ run105({value: true, dense: false}); }
{ type Options106<T> = {value?: T | boolean; dense?: boolean}; function run106<T>({value = true, dense = false}: Options106<T>) {} run106({value: true, dense: false}); }
{ run107({value: true, dense: false}); }
{ interface Options108<T> {value?: T | boolean; dense?: boolean} function run108<T>({value = true, dense = false}: Options108<T>) {} run108({value: true, dense: false}); }
{ run109({value: true, dense: false}); }
{ run110(true); }
{ type Options111<T extends boolean> = {value?: T | boolean; dense?: boolean}; function run111<T extends boolean>({value = true, dense = false}: Options111<T>) {} run111({value: true, dense: false}); }
{ run112({value: true, dense: false}); }
{ run113(true); }
{ run114(true); }
{ run115(true); }
{ run116(true); }
{ run117(true); }
{ run118(true); }
{ run119(true); }
{ run120({value: true}); }
{ function run121({first = true, second = false}: {first?: boolean; second: boolean}) {} run121({first: true, second: false}); }
{ function run122({one = true, two = true}: {one?: boolean; two?: boolean}) {} run122({one: /* keep */ true, two: true}); }
{ function run123(value = true) {} run123(true); }
{ type Run124 = boolean; function Run124(value: Run124 = true) {} Run124(true); }
{ function run125(first = true, second = false) {} run125(true, false); }
{ function run126(this: void, value = true) {} run126?.(true); }
{ function run127(this: void, first: boolean, second = false, third = true) {} run127(true, false, true); }
{ const run128: ((first?: boolean) => void) | ((second?: boolean) => void) = (value = true) => {}; run128(true); }
{ function run129(value = true) {} (run129 satisfies (value?: boolean) => void)(true as boolean); }
{ function run130(value = true) {} run130!(true!); }
{ function run131({unit = "px"}: {unit?: string}) {} run131({unit: "px"}); }
{ function run132({unit = "px"}) {} run132({unit: "px"}); }
{ interface Options133 {unit?: string} function run133({unit = "px"}: Options133) {} run133({unit: "px"}); }
{ interface Base134 {unit?: string} interface Options134 extends Base134 {other134?: number} function run134({unit = "px"}: Options134) {} run134({unit: "px"}); }
{ type Options135<Type> = {[Key in keyof Type]?: Type[Key]}; function run135({unit = "px"}: Options135<{unit: string}>) {} run135({unit: "px"}); }
{ function run136({unit = "px"}: {unit?: string}, enabled = true) {} run136({unit: "px"}, true); }
{ function run137({one = true, two = false}: {one?: boolean; two?: boolean}, last = true) {} run137({one: true, two: false}, true); }
{ run138?.({value: true}, ...[1, 2]); }
{ function run139({unit = "px"}: {unit?: string} | undefined = {}) {} run139({unit: "px"}); }
{ const run140: (value: boolean) => void = (value = true) => {}; run140(true); }
{ const run141: (first: boolean, second?: boolean) => void = (first = true, second = false) => {}; run141(true, false); }
{ const run142: ((first?: boolean) => void) | ((second: boolean | undefined) => void) = (value = true) => {}; run142(true); }
{ const run143: ((first: boolean | undefined) => void) | ((second?: boolean) => void) = (value = true) => {}; run143(true); }
{ const run144: (...values: [value?: boolean]) => void = (value = true) => {}; run144(true); }
{ const run145: <T>(value?: T) => T = (value = true as any) => value; run145(true); }
{ const run146: {(): false; (value: boolean): true} = (value = true): any => value; run146(true); }
{ const run147: <T>(options: {value?: T}) => T = ({value = true as any}) => value; const result147 = run147({value: true}); }
{ const run148: {(options: {value?: false}): false; (options: {value?: boolean}): true} = ({value = true}): any => value; const result148 = run148({value: true}); }
{ function run149({unit = "px"}: {unit: string}) {} run149({unit: "px"}); }
{ interface Base150 {unit?: string} interface Options150 extends Base150 {unit: string} function run150({unit = "px"}: Options150) {} run150({unit: "px"}); }
{ type RequiredOptions151<Type> = {[Key in keyof Type]-?: Type[Key]}; function run151({unit = "px"}: RequiredOptions151<{unit?: string}>) {} run151({unit: "px"}); }
{ function run152({unit = "px", kind}: {unit?: string; kind: "a"} | {unit: string; kind: "b"}) {} run152({unit: "px", kind: "b"}); }
{ function run153({unit = "px", kind}: {unit?: string; kind: "a"} | {unit?: string; kind: "b"}) {} run153({unit: "px", kind: "b"}); }
{ function run154({kind = "a"}: {kind?: "a"; callback: (item: string) => void} | {kind?: "b"; callback: (item: number) => void}) {} run154({kind: "a", callback: item => item}); }
{ const run155: (options: {unit?: string} | {other155: boolean}) => void = ({unit = "px"}: any) => {}; run155({unit: "px"}); }
{ function run156({unit = "px"}: {unit?: string} & {other156?: boolean}) {} run156({unit: "px"}); }
{ function run157({unit = "px"}: {unit?: string}) {} run157(({unit: "px"})); }
{ function run158({unit = "px"}: {unit?: string}) {} run158(({unit: "px"}) satisfies {unit: string}); }
{ function run159({unit = "px"}: {unit?: string}) {} run159(({unit: "px"}) satisfies {unit?: string}); }
{ function run160({unit = "px"}: {unit: string}) {} run160({unit: "px"} satisfies {unit?: string}); }
{ function run161({unit = "px"}: {unit?: string}) {} run161(({unit: "px"} satisfies {unit?: string}) satisfies {unit: string}); }
{ function run162({unit = "px"}: {unit?: string}) {} run162(({unit: "px"} satisfies {unit?: string})! satisfies {unit: string}); }
{ function run163({one = true, two = false}: {one?: boolean; two: boolean}, last = true) {} run163({one: true, two: false}, true); run163({one: true, two: false}, true); }
