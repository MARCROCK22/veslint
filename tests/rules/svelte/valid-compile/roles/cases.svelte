<script lang="ts">
	const role = 'button';
</script>

<div role="BUTTON"></div>
<div role="nope button" onclick={() => {}}></div>
<div {role} onclick={() => {}}></div>
<div role="widget"></div>
<area role="link" alt="x" />
<img src="a.png" alt="a photo" />
<img src="a.png" alt="a photo" aria-hidden="true" />
<p title="&notin; &notit; &#x110000;">&NotEqualTilde;&copy</p>
{const twice = role + role}
{let count = $state(0)}
<button onclick={() => count++}>{twice}{count}</button>
