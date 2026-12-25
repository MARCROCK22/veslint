<script lang="ts">
export const first = /é/.test('é') === true
</script>
<script setup lang="ts">
const props = defineProps<{ value: boolean; loose?: boolean; text: string }>();
const same = props.value === false
const kept = props.loose === true;
const both = 'é' + String((props.value && same) !== true);
function read(): boolean { return true === (props.text.includes('x')) }
const typed: boolean = props.value;
const text: string = props.text;
const results = ['é' && typed === true, typed !== true, false === (typed && first), text.includes('x') !== false]
</script>
<template>
	<p v-if="value === true" :title="text.includes('x') === false ? 'x' : ''">{{ same === true }}{{ kept }}{{ both }}{{ read() }}</p>
</template>
