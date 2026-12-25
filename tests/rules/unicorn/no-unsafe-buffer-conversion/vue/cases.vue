<script lang="ts">
export const copy = (view: Uint8Array) => new Uint8Array(view.buffer);
</script>

<script setup lang="ts">
const bytes = new Uint8Array(3);
const shared = new Uint16Array(bytes.buffer);
</script>

<template>
  <p :title="String(bytes.buffer.slice(0))">{{ new Uint8Array(bytes.buffer) }} {{ shared }}</p>
</template>
