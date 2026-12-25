<script lang="ts">
class StaticA {
  static a = 1;
  static b() { return StaticA.a; }
}
class SubA extends StaticA { static c() { return StaticA.b(); } }
</script>
<script setup lang="ts">
class StaticB {
  static a = 1;
  static b() { return StaticB.a; }
}
class SubB extends StaticB { static c() { return StaticB.b(); } }
</script>
<template>
  <button @click="() => { class Inner { static a = 1; static b() { return Inner.a; } } }">a</button>
</template>
