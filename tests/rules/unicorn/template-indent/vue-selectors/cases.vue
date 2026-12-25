<script lang="ts">
declare function dedent(strings: TemplateStringsArray | string): string;
  export const first = dedent`
a
  b
`;
</script>
<script setup lang="ts">
declare const value: string;
const second = dedent`
      a
`;
</script>
<template>
    <p :title="dedent`
a
`">{{ dedent`
a
` }}{{ /* HTML */ `
a
` }}{{ second }}{{ value }}</p>
</template>
<style>
p {
    color: red;
}
</style>
