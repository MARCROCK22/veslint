<script lang="ts">
export const before = eval('1');
export default { name: 'x', methods: { run() { return this.eval('1'); } } };
</script>
<script setup lang="ts">
/* global window */
const indirect = eval;
window.eval('1');
const all = globalThis['eval'];
</script>
<template>
  <p :title="eval('1')" @click="globalThis.eval('1')">{{ indirect }}{{ all }}{{ eval('1') }}</p>
</template>
