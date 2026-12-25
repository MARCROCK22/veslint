<script module lang="ts">
  export const draw = (context: any) => context.putImageData(context.getImageData(0, 0, 1, 1), 0, 0);
</script>
<script lang="ts">
  let { context, canvas, loadImage } = $props();
  context.drawImage(loadImage(canvas.toDataURL()));
  const image = loadImage(canvas.toDataURL());
</script>
<button onclick={() => context.drawImage(loadImage(canvas.toDataURL()))}>{context.drawImage(image)}</button>
{#if canvas}
  {@const data = context.getImageData(0, 0, 1, 1)}
  {context.putImageData(data, 0, 0)}
{/if}
