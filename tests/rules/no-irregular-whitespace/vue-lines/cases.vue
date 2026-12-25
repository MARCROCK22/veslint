<script lang="ts">
// The lines of vue-eslint-parser do not end at a line separator, and those of ESLint do.
export const before = ['a b', /a b/];
export const separator = 'a b';
export const after = ['a b', /a b/, 'a '];
export const long = 'a long string over the place, by its line and its column, of   the next one';
export const a = { a: ' ' }; 
export const both = ` `; export const last = '   ';
export const end = ' ';
</script>
<template><p title=" ">{{ ' ' }}</p></template>
