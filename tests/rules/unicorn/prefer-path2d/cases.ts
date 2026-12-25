declare const canvas: HTMLCanvasElement, items: number[], anything: any;
const context = canvas.getContext('2d')!;
function draw() {
  context.beginPath();
  context.moveTo(0, 0);
  context.lineTo(1, 1);
  context.stroke();
  requestAnimationFrame(draw);
}
draw();
for (const item of items) {
  context.moveTo(item, 0);
  context.lineTo(item, 1);
  context.fill('evenodd');
}
while (items.length) {
  context.beginPath();
  context.rect(0, 0, 1, 1);
  context.beginPath();
  context.rect(0, 0, 1, 1);
  context.arc(0, 0, 1, 1, 1);
  context.fill();
  for (;;) {
    context.rect(0, 0, 1, 1);
    context.isPointInPath(0, 0);
    context.closePath();
  }
}
const once = () => {
  context.moveTo(0, 0);
  context.lineTo(1, 1);
  context.stroke();
};
once();
const helper = () => {
  context.moveTo(0, 0);
  context.lineTo(1, 1);
  context.stroke();
};
const loop = () => helper();
setInterval(loop, 1);
window.setInterval(() => {
  context.ellipse(0, 0, 1, 1, 1, 1, 1);
  context.roundRect(0, 0, 1, 1);
  context.clip();
}, 1);
window?.setInterval(() => {
  context.moveTo(0, 0);
  context.lineTo(1, 1);
  context.stroke();
}, 1);
function typed(a: CanvasRenderingContext2D, b: OffscreenCanvasRenderingContext2D, ctx: { moveTo: any; lineTo: any; stroke: any }) {
  for (;;) {
    a.moveTo(0, 0);
    b.moveTo(0, 0);
    a.lineTo(1, 1);
    b.lineTo(1, 1);
    a.stroke();
    b.stroke();
    ctx.moveTo(0, 0);
    ctx.lineTo(1, 1);
    ctx.stroke();
  }
}
function generic<T extends CanvasRenderingContext2D, U>(a: T, b: U & CanvasRenderingContext2D, c: any, d: CanvasRenderingContext2D | null) {
  do {
    a.moveTo(0, 0);
    a.lineTo(1, 1);
    a.stroke();
    b.moveTo(0, 0);
    b.lineTo(1, 1);
    b.stroke();
    c.moveTo(0, 0);
    c.lineTo(1, 1);
    c.stroke();
    d!.moveTo(0, 0);
    d!.lineTo(1, 1);
    (d as CanvasRenderingContext2D).stroke();
    d?.moveTo(0, 0);
    d?.lineTo(1, 1);
    d?.stroke();
  } while (true);
}
function untyped(ctx: any, other: any) {
  for (const a in ctx) {
    ctx.moveTo(0, 0);
    ctx.lineTo(1, 1);
    ctx.stroke();
    other.moveTo(0, 0);
    other.lineTo(1, 1);
    other.stroke();
    (other as CanvasRenderingContext2D).moveTo(0, 0);
    (other as CanvasRenderingContext2D).lineTo(1, 1);
    (other as CanvasRenderingContext2D).stroke();
  }
}
for (const item of items) {
  const inner = anything.getContext('2d');
  inner.moveTo(0, 0);
  inner.lineTo(1, 1);
  inner.stroke();
  const gl = anything.getContext('webgl');
  gl.moveTo(0, 0);
  gl.lineTo(1, 1);
  gl.stroke();
  let written = anything.getContext('2d');
  written = 1;
  written.moveTo(0, 0);
  written.lineTo(1, 1);
  written.stroke();
  anything.ctx.moveTo(0, 0);
  anything.ctx.lineTo(1, 1);
  anything.ctx.stroke();
  anything.getContext('2d').moveTo(0, 0);
  anything.getContext('2d').lineTo(1, 1);
  anything.getContext('2d').stroke();
  const { ctx } = anything;
  ctx.moveTo(0, 0);
  ctx.lineTo(1, 1);
  ctx.stroke(new Path2D());
  ctx.isPointInStroke(0, 0);
}
class Scene {
  ctx = canvas.getContext('2d')!;
  draw() {
    for (;;) {
      this.ctx.moveTo(0, 0);
      this.ctx.lineTo(1, 1);
      this.ctx.fill('nonzero');
      this['ctx'].arc(0, 0, 1, 1, 1);
    }
  }
}
