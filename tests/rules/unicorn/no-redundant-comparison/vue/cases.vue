<script lang="ts">
const limit = 1 as number;
export const first = (a: number, b: number) => 'é' && a === b && a === limit && b === limit
</script>
<script setup lang="ts">
const props = defineProps<{ a: number; b: number }>();
const { a, b } = props;
const same = a > 0 && b > 1 && a === b
const other = a === 1 && a !== 2 && a !== b;
const members = props.a === 1 && props.a !== 2;
const x: number = props.a;
const y: number = props.b;
const results = ['é' && (x === y && x === 1 && y === 1), x > 0 && x > 1, x === 1 && x !== 2 && y > 0]
</script>
<template>
	<p v-if="a === 1 && a !== 2" :title="a === b && a === 1 && b === 1 ? 'x' : ''">{{ same && a === 1 && a !== 2 }}{{ other }}{{ members }}</p>
</template>
