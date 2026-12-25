<script lang="ts">
export const draw = (context: CanvasRenderingContext2D) => {
  for (;;) {
    context.moveTo(0, 0);
    context.lineTo(1, 1);
    context.stroke();
  }
};
</script>
<script setup lang="ts">
declare const canvas: HTMLCanvasElement;
const context = canvas.getContext('2d')!;
function frame() {
  context.moveTo(0, 0);
  context.lineTo(1, 1);
  context.stroke();
  requestAnimationFrame(frame);
}
function once() {
  context.moveTo(0, 0);
  context.lineTo(1, 1);
  context.stroke();
}
</script>
<template>
  <button @click="() => { for (;;) { context.moveTo(0, 0); context.lineTo(1, 1); context.stroke(); } }">a</button>
  <button @click="requestAnimationFrame(once)">a</button>
</template>
