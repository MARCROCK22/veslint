<script lang="ts">
export const draw = (context: any, canvas: any) => context.putImageData(context.getImageData(0, 0, 1, 1), 0, 0);
</script>
<script setup lang="ts">
declare const context: any, canvas: any, loadImage: any;
context.drawImage(loadImage(canvas.toDataURL()));
const image = loadImage(canvas.toDataURL());
context.drawImage(image);
</script>
<template>
  <button @click="context.drawImage(loadImage(canvas.toDataURL()))">a</button>
</template>
