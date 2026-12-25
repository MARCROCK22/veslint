<script lang="ts">
document.body.innerHTML = '';
while (document.body.firstChild) document.body.removeChild(document.body.firstChild);
</script>
<script setup lang="ts">
let element = document.body;
let anything: any = element;
element.innerHTML = '';
element.replaceChildren();
element.append('a');
while (element.firstChild) {
  element.firstChild.remove();
}
</script>
<template>
  <button @click="() => { element.innerHTML = ''; }">a</button>
  <button @click="() => element.innerHTML = ''">a</button>
  <button @click="() => { element.replaceChildren(); element.append('a'); }">a</button>
  <button @click="() => { anything.innerHTML = ''; }">a</button>
  <p>{{ element.id }}</p>
</template>
