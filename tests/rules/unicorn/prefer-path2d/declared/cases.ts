interface CanvasRenderingContext2D { a: 1 }
type Alias = OffscreenCanvasRenderingContext2D | null;
interface Child extends OffscreenCanvasRenderingContext2D {}
type Loop = Loop;
export function f(a: Alias, b: Child, c: readonly number[], d: unknown, context: Loop) {
  for (;;) {
    a!.moveTo(0, 0);
    a!.lineTo(1, 1);
    a!.stroke();
    b.moveTo(0, 0);
    b.lineTo(1, 1);
    b.stroke();
    (d as CanvasRenderingContext2D).moveTo(0, 0);
    (d as CanvasRenderingContext2D).lineTo(1, 1);
    (d as CanvasRenderingContext2D).stroke();
    (d as any satisfies Alias).moveTo(0, 0);
    (d as any satisfies Alias).lineTo(1, 1);
    (d as any satisfies Alias).stroke();
    context.moveTo(0, 0);
    context.lineTo(1, 1);
    context.stroke();
  }
}
