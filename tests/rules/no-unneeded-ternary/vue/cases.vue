<script setup lang="ts">
const props = defineProps<{ a: number }>();
const b = props.a === 1 ? false : true;
</script>
<template><p :title="a ? true : false">{{ b ? true : false }}</p></template>
