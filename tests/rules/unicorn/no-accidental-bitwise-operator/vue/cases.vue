<script setup lang="ts">
const { node, options } = defineProps<{ node: any; options: any }>();
/* ñ 😀 */ const child = node & node.child;
const all = options | {};
</script>
<template><p v-if="node & node.child">{{ options | '' }}{{ child }}{{ all }}</p></template>
