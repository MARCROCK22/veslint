<template>
  <div>
 <p :a="1">a</p>
     <p>b</p>
     <p
       :b="[
           1,
         2
      ]">{{ 1 +
       2 }}</p>
  </div>
</template>

<script lang="ts">
export const a = 1;
 /* first in a line */ let b = 1;
 // a line of its own
 let c = 2;
   let d = {
   e: 1,
   f: 2,
 };
  foo(b,
  c,  d);
</script>
