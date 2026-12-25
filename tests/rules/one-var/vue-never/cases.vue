<script lang="ts">
const a = 1; const b = 2, c = 3;
let d;
export default { data() { var e; var f, g; } };
</script>

<script setup lang="ts">
const h = 1, i = 2;
let j; let k;
</script>

<template>
	<p :a="() => { let l; let m; }" @b="const n = 1; const o = 2, q = 3;">{{ (() => { let r, s; })() }}</p>
</template>
