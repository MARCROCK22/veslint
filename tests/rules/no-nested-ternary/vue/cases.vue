<script setup lang="ts">
const props = defineProps<{ a: boolean; b: boolean }>();
const text = props.a ? 1 : props.b ? 2 : 3;
</script>
<template><p :title="a ? 'x' : b ? 'y' : 'z'">{{ text }}{{ a ? 1 : b ? 2 : 3 }}</p></template>
