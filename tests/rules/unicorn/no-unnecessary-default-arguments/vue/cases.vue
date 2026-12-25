<script lang="ts">
export function outer(text = 'ñ', { size = 1 }: { size?: number } = {}) { return text + size; }
outer('ñ'); outer('a', { size: 1 });
</script>
<script setup lang="ts">
const inner = (text = '😀') => text;
const first = inner('😀') + outer('ñ', { size: 1 });
</script>
<template><p :title="inner('😀')">{{ outer('ñ') }} {{ first }}</p></template>
