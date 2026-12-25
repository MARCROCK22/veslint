<script lang="ts" generics="T_a extends { key_name: string }, U, const V_b = T_a['key_name'], good_name = <X_y>(p_p: X_y) => void">
  type W_c = V_b;
  interface I_d<Y_e> { a_a: Y_e }
  let { rows, pick_one }: { rows: T_a[]; pick_one: (row_item: T_a) => U } = $props();
  export type { W_c, I_d };
</script>
{#each rows as row_item (row_item.key_name)}{pick_one(row_item)}{/each}
