declare const test: boolean;
declare const box: { x: number; y: number; m(n: number): number; n(n: number): number };
declare let let_: Record<string, number>;
const property = test ? box.x : box.y;
const mixed = test ? box.x : box['y'];
const quoted = test ? box['x'] : box["y"];
const calls = test ? box.m(1) : box.n(1);
const optional = test ? box?.x : box?.y;
const objects = test ? { x: 1 }.x : { x: 1 }.x;
const parens = test ? (box).x : (box).y;
const called = (box.m(1) ? box.x : box.y) + 1;
const base = test ? box.x : let_.x;
test ? let_.x : let_.y
{
  let let1 = 1
  test ? let_.x : let_.y
}
