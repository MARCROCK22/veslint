<script lang="ts">
const none = -1;
export const first = 'é'.length === none
</script>
<script setup lang="ts">
const props = defineProps<{ items: string[]; set: Set<string>; loose: { length: number } }>();
const never = props.items.length < 0
const always = 'é' + String(0 <= props.items.length) + String(props.set.size >= 0);
const kept = props.loose.length < 0;
const list: string[] = props.items;
const results = ['é' && list.length < 0, list.length >= 0, 0 > list.length, list.length === none, list.length > 0]
</script>
<template>
	<p v-if="items.length < 0" :title="items.length === -1 ? 'x' : ''">{{ items.length >= 0 }}{{ never }}{{ always }}{{ kept }}</p>
</template>
