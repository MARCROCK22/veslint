<docs> </docs>
<script lang="ts">
const list = [1, 2, 3];
for (let index = 0; index < list.length; index++) {
  console.log(list[index]);
}
for (let index = 0; index < list.length; index += 1) {
  console.log(index);
  const element = list[index];
  console.log(index, element);
}
for (let index = 0; index < list.length; index += 1) {
  console.log(index);

  const element = list[index];
  console.log(element);
}
export {};
</script>
