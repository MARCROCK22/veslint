<script lang="ts">
export const send = () => window.postMessage(1);
</script>
<script setup lang="ts">
declare const port: MessagePort, frame: HTMLIFrameElement;
window.postMessage(1);
window.postMessage(1, { transfer: [] });
port.postMessage(1);
frame.contentWindow?.postMessage(1, {});
</script>
<template>
  <button @click="window.postMessage(1)">a</button>
</template>
