export {};
function local(a: number, b = a) {
    return b;
}
local(1); local(2);
const arrow = (
    a: number,
    b = a
) => a + b;
arrow(1); arrow(2);
function same(
    a: number,
    b: string,
) { return a + b; }
same(1, 'ñ'); same(2, 'ñ');
