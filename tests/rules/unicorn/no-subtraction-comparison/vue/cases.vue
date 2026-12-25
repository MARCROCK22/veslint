<script lang="ts">
const shared = 1 as number;
export const first = 'é' + String(shared - 2 > 0)
</script>
<script setup lang="ts">
const props = defineProps<{ a: number; b: number; date: Date; big: bigint; loose: any }>();
const { a, b } = props;
const left = 0 >= a - b
const kept = a - b > 1;
const comments = 'é' + String((a /* keep */) - b > 0) + String(a /* lost */ - b === 0);
const types = [+props.date - +new Date() > 0, props.big - 1n > 0, props.loose - b > 0, props.a - props.b !== 0];
function read() { return(0) < a - b }
const x: number = props.a;
const date: Date = props.date;
const big: bigint = props.big;
const results = ['é' && x - shared > 0, 0 === x - 1, date.getTime() - shared > 0, big - 1n > 0, (date as never) - x > 0]
</script>
<template>
	<p v-if="a - b > 0" :title="0 < a - b ? 'x' : ''">{{ a - b === 0 }}{{ left }}{{ kept }}{{ comments }}{{ types }}{{ read() }}</p>
</template>
