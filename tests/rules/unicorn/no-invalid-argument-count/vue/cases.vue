<script lang="ts">
export function outer(text: string) { return text; }
outer('ñ', 1);
</script>
<script setup lang="ts">
const inner = () => '😀';
inner(1); outer('a', 2); parseInt('1', 2, 3);
</script>
<template><p :title="outer('a', 1)">{{ inner(1) }} {{ parseInt('1', 2, 3) }}</p></template>
