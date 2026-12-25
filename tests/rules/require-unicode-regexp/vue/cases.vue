<script lang="ts">
export const before = /a/;
</script>
<script setup lang="ts">
const a = new RegExp('a');
const b = new RegExp('a', 'g');
</script>
<template><p :title="'x'.replace(/a/, '')">{{ a }}{{ b }}{{ new RegExp('a') }}</p></template>
