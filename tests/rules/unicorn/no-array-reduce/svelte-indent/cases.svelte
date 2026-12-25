<script lang="ts">
const list: number[] = [1];
declare function join(a: number, b: number): number;
const first = list.reduce((sum, value) => join(sum, value), 0);
</script>

<p
   title="a"
   class="b"
>text</p>
<div>
     <button
        title="c" onclick={() => {
          const inner = list.reduce((sum, value) => join(sum, value), 0);
          join(inner, 1);
        }}>x</button>
</div>
