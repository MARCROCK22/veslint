<script setup lang="ts">
const props = defineProps<{ a?: boolean }>();
const text = props.a ? 1 : 2;
</script>
<template><p :title="a ? 'x' : 'y'">{{ text }}{{ a ? 1 : 2 }}</p></template>
