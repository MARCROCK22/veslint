<!-- lowercase html -->
<script lang="ts">
// lowercase in the script
/* lowercase */ export default {}; /* Uppercase */
</script>

<script setup lang="ts">// lowercase in the first line
/* inline */ const a = 1; /* end */
// second
// third
/* at the end */</script> <!-- after -->

<template>
	<!-- lowercase in the template -->
	<p :a="/* in an attribute */ a" @b="/* in a handler */ a; // a line">{{ /* in a mustache */ a }}</p>
</template>

<style>
/* lowercase in a style */
</style>
