<script lang="ts">
export const first = true && 'é'.length
</script>
<script setup lang="ts">
const props = defineProps<{ value: boolean; text: string }>();
const text = false || String(props.value)
true && [1].includes(1)
const both = 'é' + String(props.value && true);
function read() { return'x' && props.text }
const typed: boolean = props.value;
const results = ['é' && (typed && true), false || typed, typed || false, true && typed]
</script>
<template>
	<p v-if="value && true" :title="false || text">{{ true && text }}{{ both }}{{ read() }}</p>
	<button @click="() => true && value">é</button>
</template>
