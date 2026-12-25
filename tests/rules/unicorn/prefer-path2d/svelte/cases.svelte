<script module lang="ts">
  export const draw = (context: CanvasRenderingContext2D) => {
    for (;;) {
      context.moveTo(0, 0);
      context.lineTo(1, 1);
      context.stroke();
    }
  };
</script>
<script lang="ts">
  declare const canvas: HTMLCanvasElement;
  const context = canvas.getContext('2d')!;
  function frame() {
    context.moveTo(0, 0);
    context.lineTo(1, 1);
    context.stroke();
  }
  function never() {
    context.moveTo(0, 0);
    context.lineTo(1, 1);
    context.stroke();
  }
</script>
<button onclick={() => requestAnimationFrame(frame)}>a</button>
<button onclick={() => {
  for (;;) {
    context.rect(0, 0, 1, 1);
    context.rect(0, 0, 1, 1);
    context.fill();
  }
}}>a</button>
{#each [1, 2] as item}
  {context.moveTo(item, 0)} {context.lineTo(item, 1)} {context.stroke()}
{/each}
