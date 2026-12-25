<script module lang="ts">
  const shared = 'ñ 😀';
  const global = /a/g;
  let first;
  while ((first = global.exec(shared)) !== null) console.log(first);
  const across = /a/g;
  let last;
</script>

<script lang="ts">
  while ((last = across.exec(shared)) !== null) console.log(last);
  const own = 'foo';
  const pattern = /o/g;
  let found;
  while ((found = pattern.exec(own)) !== null) {
    console.log(found);
  }
  const other = /o/g;
  let used;
  while ((used = other.exec(own)) !== null) console.log(used);
  const read = /o/g;
  let some;
  while ((some = read.exec(own)) !== null) console.log(some);
  let late;
  while ((late = across.exec(own)) !== null) console.log(late);
</script>

<p>{used}{read}</p>
