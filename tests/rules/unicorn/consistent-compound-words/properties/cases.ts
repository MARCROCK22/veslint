declare const other: any;
const object = { metaData: 1, callBack() {}, get payLoad() { return 1; }, 'webSite': 1, ['userName']: 1, [other.userName]: 1, __proto__: null };
object.metaData = 2;
object.metaData += 2;
object.metaData++;
other.a.callBack = object.metaData;
other.callBack();
other.callBack.x = 1;
({ a: other.toolTip } = other);
[other.toolTip] = other;
other?.toolTip;
delete other.toolTip;
const { userName, webSite: website } = other;
class CheckBox { metaData = 1; #metaData = 2; static feedBack() {} get webSite() { return this.#metaData; } constructor(private passWord: string, public headLine = 1) {} set webSite(value) {} static { this.feedBack(); } }
abstract class A { abstract metaData: string; abstract callBack(): void; accessor weekEnd = 1; declare subType: string; }
interface MetaData { payLoad: string; callBack(downLoad: number): void; readonly subTitle?: string }
type T = { payLoad: string; callBack(): void };
enum WorkFlow { subType = 1, 'subTree' = 2 }
const userData = { userName, metaData: other as MetaData };
export { userData as metaData, website, CheckBox, A, WorkFlow };
let t: T;
