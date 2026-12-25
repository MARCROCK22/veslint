<script lang="ts">
export const before = /(a)/;
</script>
<script setup lang="ts">
const a = new RegExp('(a)');
</script>
<template><p :title="'x'.replace(/(a)/, '')">{{ a }}{{ new RegExp('(a)') }}</p></template>
