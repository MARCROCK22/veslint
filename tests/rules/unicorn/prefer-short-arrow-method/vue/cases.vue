<script lang="ts">
export default { name() { return 'ñ'; }, data() { return { a: 1 }; }, setup: () => 1 };
</script>
<script setup lang="ts">
const object = { a() { return 1; }, async b(x: number): Promise<string> { return `😀${x}`; }, c() { return this; } };
</script>
<template><p :title="String({ a() { return 1; } })" @click="object.b({ a() { return 1; } }.a())">{{ { a() { return 1; } } }}</p></template>
