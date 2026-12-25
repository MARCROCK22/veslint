<script lang="ts">
function remove() {
	let values = [1, 2, 3];
	values.splice(1, 1);
	return values.length;
}

let top = [1, 2, 3];
top.splice(1, 1);
</script>
<script setup lang="ts">
let own = [1, 2, 3];
own.splice(1, 1);
let ñandú = ['é', '😀'];
ñandú.splice(1, 1);
let used = [1, 2, 3];
used.splice(1, 1);
</script>
<template>
  <p :title="used.length">ñ {{ used.length }}</p>
  <button @click="let local = ['é']; local.splice(1, 1); top.splice(1, 1);">😀</button>
</template>
