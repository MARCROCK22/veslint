<script lang="ts"> {

    const inner = 1;
    console.log(inner);

} {

    console.log("x"); {

        console.log("y");

    }

}
var old = 1;
function Not_camel (Some_argument: number): number {

    return Some_argument;

}
</script>

{#snippet Row_item(Some_value: string)}
	{Some_value}
{/snippet}
{#each [Not_camel(2), old] as Each_item}
	{Each_item}
	<input type="number" bind:value={() => old, (New_value) => {

	    old = New_value;

	}} />
{/each}
{@render Row_item("a")}
