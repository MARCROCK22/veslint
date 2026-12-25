<script lang="ts">
declare function a(value: unknown, context?: unknown): any;
declare function b(...values: unknown[]): any;
  export @a class C1 {}
@a
export class C2 {}
@a @b() export default class extends Object {}
</script>
<template><p>Text</p></template>
