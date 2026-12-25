<script lang="ts">
export function outer(options = { text: 'ñ' }) { return options; }
</script>
<script setup lang="ts">
const inner = ({ text } = { text: '😀' }) => text;
</script>
<template><button @click="(a = { b: 1 }) => outer(a as any)">{{ inner() }}</button></template>
