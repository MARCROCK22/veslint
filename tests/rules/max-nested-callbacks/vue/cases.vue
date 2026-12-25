<script lang="ts">
export const a = [1].map((x) => [x].map((y) => y));
</script>
<script setup lang="ts">
const call = (f: () => void) => f();
call(() => { call(() => {}); });
</script>
<template><p @click="call(() => call(() => {}))">x</p></template>
