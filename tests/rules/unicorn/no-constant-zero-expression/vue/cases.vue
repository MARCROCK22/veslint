<script lang="ts">
const five = 5;
export const first = 'é' + String(five * 0)
</script>
<script setup lang="ts">
const props = defineProps<{ a: number; big: bigint }>();
const { a } = props;
const times = a * 0
const others = ['é'.length & 0, 0 / a, a / 0, a + 0, props.big * 0n];
const comments = [5 * /* keep */ 0, 0 & five];
function read() { return(5)*0 }
const x: number = props.a;
const big: bigint = props.big;
const results = ['é' && x * 0, big * 0n, 0 / x, x & 0]
</script>
<template>
	<p v-if="a * 0" :title="String(5 * 0)">{{ 0 * 5 }}{{ times }}{{ others }}{{ comments }}{{ read() }}</p>
</template>
