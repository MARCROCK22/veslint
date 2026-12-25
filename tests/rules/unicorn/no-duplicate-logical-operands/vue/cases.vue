<script lang="ts">
const shared = 'é' as string;
export const first = shared && shared
</script>
<script setup lang="ts">
const props = defineProps<{ a: string; b: string }>();
const { a, b } = props;
const members = 'é' && (props.a || props.a)
const nested = a && b && a;
const comments = [(a /* keep */) && a, a /* lost */ && a];
function read() { return(a)||a }
</script>
<template>
	<p v-if="a && a" :title="a || a">{{ a && b && b }}{{ members }}{{ nested }}{{ comments }}{{ read() }}</p>
</template>
