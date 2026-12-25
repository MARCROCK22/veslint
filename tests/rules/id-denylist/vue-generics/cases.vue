<script setup lang="ts" generic="T_a extends { key_name: string }, U, const V_b = T_a['key_name']">
const props = defineProps<{ rows: T_a[]; pick_one: (row_item: T_a) => U }>();
type W_c = V_b;
</script>

<template><p v-for="row_item in props.rows">{{ props.pick_one(row_item) }}</p></template>
