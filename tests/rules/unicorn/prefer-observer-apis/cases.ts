declare const element: HTMLElement, anything: any, unknownValue: unknown;
declare const svg: SVGRectElement, node: Node, div: HTMLDivElement | null, text: Text;
declare const size: { offsetWidth: number; width: number };
interface Emitter { addEventListener(name: string, listener: () => void): void }
declare const emitter: Emitter, media: MediaQueryList, viewport: VisualViewport, view: Window & { a: 1 };
declare function use(...values: unknown[]): void;
window.addEventListener('resize', () => element.offsetWidth);
window.addEventListener('scroll', () => { use(div?.getBoundingClientRect()); });
window.addEventListener('resize', () => (div!).clientHeight);
window.addEventListener('resize', () => svg.clientWidth);
window.addEventListener('resize', () => (node as any).clientWidth);
window.addEventListener('resize', () => (text as any as { clientWidth: number }).clientWidth);
window.addEventListener('resize', () => anything.offsetParent);
window.addEventListener('resize', () => (unknownValue as Element).clientTop);
window.addEventListener('resize', () => size.offsetWidth);
window.addEventListener('resize', () => size.width);
window.addEventListener('resize', () => viewport.width);
window.addEventListener('resize', () => view.innerWidth);
window.addEventListener('resize', () => innerWidth);
window.addEventListener('resize', () => { innerWidth = 1; });
window.addEventListener('resize', () => { [innerWidth] = [1]; });
window.addEventListener('resize', () => { ({ innerWidth } = window as any); });
window.addEventListener('resize', () => use({ innerWidth }));
window.addEventListener('resize', () => use({ innerWidth: 1 }));
window.addEventListener('resize', () => use(window.visualViewport!.height));
window.addEventListener('resize', () => use((visualViewport as VisualViewport)['width']));
window.addEventListener('resize', () => use(window.document.offsetWidth));
window.addEventListener('resize', () => { const { offsetWidth = 1, ...rest } = element; });
window.addEventListener('resize', () => { const { ['client' + 'Width']: a } = element; });
window.addEventListener('resize', () => { let { a: { offsetWidth } } = anything; });
window.addEventListener('resize', ({ a = element.offsetWidth }: any) => {});
window.addEventListener('resize', () => () => element.offsetWidth);
window.addEventListener('resize', () => { const a = () => element.offsetWidth; });
window.addEventListener('resize', () => { class A { b = element.offsetWidth; } });
window.addEventListener('resize', () => { class A { b() { return element.offsetWidth; } } });
window.addEventListener(('resize'), () => element.offsetWidth, true);
window.addEventListener('resize' as const, () => element.offsetWidth);
window.addEventListener('resize', { handleEvent() { element.offsetWidth; } });
window.addEventListener('click', () => element.offsetWidth);
window.addEventListener('resize', () => element.offsetWidth, true, 1);
addEventListener('scroll', () => element.getClientRects());
addEventListener<'scroll'>('scroll', () => element['getClientRects']());
emitter.addEventListener('resize', () => element.offsetWidth);
media.addEventListener('resize', () => element.offsetWidth);
element.addEventListener('scroll', () => element.offsetWidth);
anything.addEventListener('scroll', () => element.offsetWidth);
function named() {
  if (element.scrollHeight > 1) use();
}
window.addEventListener('scroll', named);
window.addEventListener('scroll', named as EventListener);
function overload(a: string): void;
function overload(): void;
function overload(): void { use(element.scrollWidth); }
window.addEventListener('scroll', overload);
function f<T extends HTMLElement, U, V extends { offsetWidth: number }>(a: T, b: U & HTMLElement, c: V, d: V | T) {
  window.addEventListener('resize', () => a.offsetWidth);
  window.addEventListener('resize', () => b.offsetWidth);
  window.addEventListener('resize', () => c.offsetWidth);
  window.addEventListener('resize', () => d.offsetWidth);
}
function g(addEventListener: any, innerWidth: number, name: 'scroll') {
  addEventListener('resize', () => element.offsetWidth);
  window.addEventListener('resize', () => innerWidth);
  window.addEventListener(name, () => element.offsetWidth);
}
const plain = { offsetWidth: 1 }, list = [1] as any;
window.addEventListener('resize', () => plain.offsetWidth);
window.addEventListener('resize', () => list.offsetWidth);
window.addEventListener('resize', () => [1].offsetWidth);
window.addEventListener('resize', () => 'a'.offsetWidth);
window.addEventListener('resize', () => { delete element.offsetWidth; element.clientWidth! = 1; });
window.addEventListener('resize', () => { for (element.clientWidth of [1]); });
window.addEventListener('resize', () => { element.clientWidth ||= 1; });
