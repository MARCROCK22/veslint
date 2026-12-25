<script lang="ts">
const a = 1; // the last one of the first script, with spaces   </script>

<script setup lang="ts">
import { ref } from "vue"; // after an import, with spaces   
const b = ref(a); // before an import, with a tab	
import { c } from "./c"; // after another, with spaces   
console.log(b, c); // in the middle, with spaces   
console.log(c); /* a block, with spaces after it */   
export const d = 1; // before an export, with spaces   
export const e = 2; // the last one, with spaces and a no-break space   

</script>

<template>
  <p>{{ d }}</p>
</template>
