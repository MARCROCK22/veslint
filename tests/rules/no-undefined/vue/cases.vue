<script lang="ts">
export const before = undefined;
</script>
<script setup lang="ts">
const props = withDefaults(defineProps<{ a?: string }>(), { a: undefined });
function f(undefined: any) { return undefined; }
</script>
<template><p :title="undefined" v-if="props.a === undefined">{{ undefined }}{{ f(1) }}</p></template>
