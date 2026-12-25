<script setup lang="ts">
const { a, b } = defineProps<{ a: boolean; b: string }>();
</script>
<template>
	<div :title="!(a && b)" />
	<div v-if="!(a && b)">é</div>
	<div v-if="!(b === 'x' && a)">{{ !(a && b) }}</div>
	<div v-show="!(b || a) && b" />
</template>
