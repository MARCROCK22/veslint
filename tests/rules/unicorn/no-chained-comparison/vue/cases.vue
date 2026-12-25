<script lang="ts">
const shared = 1 as number;
export const first = 'é' && 0 < shared < 5
</script>
<script setup lang="ts">
const props = defineProps<{ a: number; b: number; flag: boolean }>();
const { a, b } = props;
const equality = a === b === true
const kept = (a < b) === props.flag;
const comments = 'é' + String((a /* keep */) < b < shared) + String(a /* lost */ < b < shared);
if (a < b < shared || a === b === (shared as never)) void a;
const x: number = props.a;
const results = ['é' && x < 1 < 2, x === 1 === true, (x === 1) === props.flag, 0 < x < shared]
</script>
<template>
	<p v-if="0 < a < 5" :title="a === b === flag ? 'x' : ''">{{ 0 < a < b }}{{ equality }}{{ kept }}{{ comments }}</p>
</template>
