<script lang="ts">
const strings: string[] = ['a'];
const mapped = strings.flatMap(value => [value]);
const kept = new Set([1]).values().flatMap(value => [value]);
</script>
<script setup lang="ts">
const other = strings.filter(Boolean).flatMap(value => [{ value, é: '😀' }]);
const wrapped = strings.flatMap((value, index) => [value + index]);
function create() {
	return strings.flatMap(() => {return[1];});
}
</script>
<template>
  <p :title="strings.filter(value => value).flatMap(value => [value])">ñ {{ strings.filter(value => value).flatMap(value => [value]) }}</p>
  <button @click="strings.push(...strings.flatMap((value, index) => [value + index]));">😀</button>
</template>
