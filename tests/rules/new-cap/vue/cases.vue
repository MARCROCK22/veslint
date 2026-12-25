<script lang="ts">
export default { data() { return { a: Foo(), b: new foo(), c: Array(1) }; }, props: { a: String, b: Symbol() } };
</script>

<script setup lang="ts">
const foo: any = {}, Date: any = {};
Foo(); foo.Bar(); new foo.bar(); Date.UTC(1); String(1);
</script>

<template>
	<p :a="Foo()" @b="new foo()">{{ foo.Bar() }}</p>
</template>
