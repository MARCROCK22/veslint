<script lang="ts">
	let items = ['a', 'b'];
	let text = '';
	const click = () => console.log(text);
	click();
</script>

<button on:click|once={click}>one</button>
<button on:click|once|preventDefault={click}>two</button>
<button on:click|once|capture={click}>two more</button>
<button on:click={click}>none</button>
<input bind:value={text} type="text" />
<input type="text" disabled />
<p>{@html text}</p>
{#each items as item}<b>{item}</b>{:else}{text}{/each}
{#each items as other}<i>{other}</i>{/each}
