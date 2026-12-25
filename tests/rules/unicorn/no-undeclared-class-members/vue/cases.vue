<script lang="ts">
class MembersA {
  declared = 1;
  method() { return this.declared + this.missing; }
}
</script>
<script setup lang="ts">
class MembersB {
  declared = 1;
  method() { return this.declared + this.missing; }
}
</script>
<template>
  <button @click="() => { class Inner { method() { return this.missing; } } }">a</button>
</template>
