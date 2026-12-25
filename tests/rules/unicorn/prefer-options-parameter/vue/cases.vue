<script lang="ts">
interface Options { a?: string }
export function outer(text = 'ñ', options?: Options) { return [text, options]; }
</script>
<script setup lang="ts">
const inner = (text = '😀', options: Options = {}) => [text, options];
const kept = (text: string, options: Options = {}) => [text, options];
</script>
<template><button @click="(a = 1, b = { c: 1 }) => outer(String(a + b.c))">{{ inner() }} {{ kept('') }}</button></template>
