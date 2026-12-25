<script lang="ts">let a = 1</script>
{#if a}
	{@const /* lead */ b /* id */ = /* init */ (a) /* trail */ }
	{@const c = a // line
	}
	{@const d: number = (a, b)}
	{b}{c}{d}
{/if}
{#key a /* key */}{a}{/key}
{@html /* html */ a}
{@debug a}
{/* only a comment */ a}
{a // line
}
<p {/* attr */ ...{ a }} title={/* value */ a /* after */}></p>
