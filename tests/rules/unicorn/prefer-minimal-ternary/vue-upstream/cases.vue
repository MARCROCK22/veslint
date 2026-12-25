<script setup lang="ts">
previous()
test ? {shared, value: 1} : {shared, value: 2};
test ? {value: 1} : {value: 2};
test ? call(a) : call(b);
</script>
<template>
  <p>{{ test ? call(a, first+second) : call(b, first-second) }}</p>
  <p>{{ test ? {shared, value: 1} : {shared, value: 2} }}</p>
  <p>{{ test ? object.method<Result < string >>(a) : object.method<Result<string>>(b) }}</p>
  <p>{{ test ? object.method(a) : object.method(b) }}</p>
  <p>{{ test ? object.store[key](a) : object.store[key](b) }}</p>
  <p>{{ test ? call(a, first+second) : call(b, first + second) }}</p>
  <p>{{ test ? call(a, {value: 1,}) : call(b, {value: 1}) }}</p>
  <p>{{ test ? [((a))] : [(b)] }}</p>
  <p>{{ test ? {value: a} : {value: b} }}</p>
  <p>{{ test ? call(c) : call(d) }}</p>
  <div :value="test ? call((a, b)) : call(c)" />
  <button @click="previous()
test ? [a] : [b];"></button>
  <button @click="previous()
test ? a + 1 : b + 1;"></button>
  <p>{{ (() => { previous()
test ? [a] : [b]; })() }}</p>
  <p>{{ (() => { previous()
test ? a + 1 : b + 1; })() }}</p>
  <p>{{ test ? call(a, first + /* keep */ second) : call(b, first + second) }}</p>
  <p>{{ test ? call(a, first + second) : call(b, first + /* keep */ second) }}</p>
</template>
