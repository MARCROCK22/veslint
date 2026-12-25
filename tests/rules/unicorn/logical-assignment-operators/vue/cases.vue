<script lang="ts">
export let shared: string | undefined;
if (!shared) shared = 'ñ';
</script>
<script setup lang="ts">
let value: string | undefined = '';
let box: { x?: { y?: string } } = {};
if (!value) {
  value = '😀';
}
if (!box.x!.y) box.x!.y = 'b';
value = value || 'a';
</script>
<template><p @click="value = value || 'b'">{{ value }}</p></template>
