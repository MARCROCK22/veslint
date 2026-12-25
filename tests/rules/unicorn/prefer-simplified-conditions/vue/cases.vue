<script setup lang="ts">
const { a, b, c, d, object, value } = defineProps<{ a: boolean; b: boolean; c: boolean; d: boolean; object: { enabled: boolean }; value: string }>();
function isFoo(input: unknown) { return !!input; }
const inScript = (a && b) || (a && c);
if (!(!a && b)) isFoo(inScript);
</script>
<template>
	<div>{{ d || (a && b) || (a && c && d) }}{{ !(!a && !b) }}{{ a || (a && b) }}</div>
	<div :title="d || (a && b) || (a && c && d)" />
	<div v-if="(object?.enabled && b) || (object?.enabled && c)" />
	<div v-if=(a&&b)||(a&&c) />
	<button @click="isFoo(1)
!(!(a === b) && !c)">x</button>
	<button @click="() => !(!a && !b)">x</button>
	<div v-if="(() => { isFoo(1)
!(!(a === b) && !c) })()" />
	<div v-if="[a].some((item) => !(!item && !b))" />
	<div v-if="[a].some((item) => (item && b) || (item && c))" />
	<div v-if="d || (a && b) || (a && c && d)" />
	<div v-if="('x' in object && a) || ('x' in object && b)" />
	<div v-if="d" /><div v-else-if="(a && b) || (a && c)" />
	<div v-show="d && (a || b) && (a || c || d)" />
	<div v-if="d || ((a && b) || (a && c))" />
	<div v-if="!(!a && b)" />
	<div v-if='(a && b) || (a && c)' />
	<div v-if="!(a !== b && c !== d)" />
	<div v-if="(value === &quot;x&quot; &amp;&amp; b) || (value === &quot;x&quot; &amp;&amp; c)" />
	<div v-show="a || (a && b)" />
	<!-- keep --><div v-if="(a && b) || (a && c)" />
	<div v-if="(a && b /* keep */) || (a && c)" />
	<div v-if="(isFoo(value) /* keep */ && a) || (isFoo(value) && b)" />
	<div v-if="!(!a && b /* keep */)" />
	<div v-if="d || (isFoo(value) && a) || (isFoo(value) && b && c)" />
	<div v-if="(Array.isArray(value) && a) || (Array.isArray(value) && b)" />
	<div v-if="((a as boolean) && b) || ((a as boolean) && c)" />
	<div v-if="a || (b && a)" /><div v-if="a || ('x' && a)" /><div v-if="'é' || ('é' && a)" />
	<div v-for="item in [(a && b) || (a && c)]" :key="String(item)">é</div>
	<div v-if="isFoo((a && b) || (a && c))" />
	<div v-if="!(!(
		a) && b)" />
</template>
