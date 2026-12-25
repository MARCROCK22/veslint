<script setup lang="ts">
/* ñ 😀 */ const wrong = (Array as any).foo;
const right = Math.max(1);
const other = (Math.PI as any)();
</script>
<template><p :title="Array.foo">{{ Math.foo }}{{ wrong }}{{ right }}{{ other }}</p></template>
