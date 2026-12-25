<template>
  <div id="root" class="a b" v-bind:key="k" @click.once.prevent="f(a); g()">
    <!-- a comment -->
    text {{ msg | up(1) | low }} more
    <p v-for="(item, index) in list" :key="item.id" v-on:[name].stop="h">{{ item }}</p>
    <my-comp v-slot:head="{ y, z = 1 }" v-model.trim="value" :same>
      <template #default="p"><br /><b>{{ p.x + y }}</b></template>
    </my-comp>
    <p v-if="a as string" @k="(e: Event) => { class A { accessor x = b; @dec m<T>(this: A, p?: T) { return p } } }">{{ }}</p>
    <p v-else>{{ (a as unknown as Foo<string>).a!.b }}</p>
    <svg viewBox="0 0 1 1"><circle r="1" /></svg>
    <math><mi>x</mi></math>
    <input value='x' :value="[1, , 3]" @input="$emit('x', $event)" @blur="function () { this.b() }" @focus="() => c()">
  </div>
</template>

<script setup lang="ts">
f(1);
</script>

<style scoped>
.a { color: v-bind(color); width: v-bind('size.w') }
</style>

<docs lang="md">
# Docs {{ no }}
</docs>
