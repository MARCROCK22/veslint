<script lang="ts">
export function exported() {}
export const exportedArrow = () => {};
const arrow = () => {};
function declared() {}
export default { data() { const inData = () => this; const free = () => {}; return { free }; }, methods: { a: function () {} } };
</script>

<script setup lang="ts">
function overload(a: string): void;
function overload(a: any) {}
const inSetup = () => {}, functionInSetup = function () {}, typed: () => void = () => {};
function declaredInSetup() {}
</script>

<template>
	<p :a="() => { const inTemplate = () => {}; function f() {} }" @b="function () { const a = () => {}; }" @c="const x = () => {};">{{ (() => { const a = function () {}; return a; })() }}</p>
</template>
