<script lang="ts">
const shared = 1 as number;
export const first = 'é' + String(shared === 1 || shared < 1)
</script>
<script setup lang="ts">
const props = defineProps<{ value: number }>();
const last = props.value <= shared && shared <= props.value
const loose = props.value >= 1 && props.value != 1;
function read() { return(shared) < 2 || shared > 2 }
const typed: number = props.value;
const results = ['é' && (typed === 1 || typed < 1), typed >= 1 && typed !== 1, typed <= shared && shared <= typed]
</script>
<template>
	<p v-if="value < 1 || value > 1" :title="value === 1 || value < 1 ? 'x' : ''">{{ value >= 1 && value !== 1 }}{{ last }}{{ loose }}{{ read() }}</p>
</template>
