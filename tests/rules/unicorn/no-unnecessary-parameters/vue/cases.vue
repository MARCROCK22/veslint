<script lang="ts">
function size(text: string, times: number) { return text.length * times; }
export const total = size('ñ', 1) + size('a', 1);
</script>
<script setup lang="ts">
const inner = (text: string, mark = '😀') => text + mark;
const first = inner('a');
const second = inner('b', '😀');
const shown = (text: string) => text;
const third = shown('a');
</script>
<template><p :title="shown('b')">{{ shown('a') }} {{ first }} {{ second }} {{ third }}</p></template>
