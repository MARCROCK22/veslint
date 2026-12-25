<script lang="ts">
export const outer: any = {}; const foo = outer.foo;
</script>
<script setup lang="ts">
const props = defineProps<{ value: any }>();
const value = props.value;
const first = props[0];
</script>
<template><button @click="() => { const target = value.target; }" @keydown="foo = value.foo">{{ (() => { const b = value.b; return b; })() }}{{ first }}</button></template>
