<script lang="ts">
'use strict';
export const shared: any = 1;
shared;
</script>
<script setup lang="ts">
'use strict';
const a: any = 1;
a;
a && a();
</script>
<template>
  <button :title="a" @click="a" @keydown="a; a()" @keyup="() => { a; 'x'; }" @focus="a.b; a.c">{{ a }}{{ a ? 1 : 2 }}</button>
</template>
