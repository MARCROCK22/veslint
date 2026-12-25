<script lang="tsx">
type Plain = { active: boolean; id: string };
declare const plain: Plain[];
plain.flatMap(value => value.active ? [value.id] : []);
plain.flatMap(value => [value.id]);
</script>
<script setup lang="tsx">
type Item = { active: boolean; id: string };
declare const array: Item[];
array.flatMap(value => value.active ? [value.id] : []);
array.flatMap(value => value.active ? [value] : []);
array.flatMap(value => [value.id]);
const nodes = array.flatMap(value => [{ id: value.id, title: 'é😀' }]);
</script>
<template><p>{{ nodes }}</p></template>
