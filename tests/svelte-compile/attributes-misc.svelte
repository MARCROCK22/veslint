<script>
	let { a } = $props();
	let v = $state('');
</script>
<div class="x{a}y" style="color: {a}" style:color={a} class:b={a}></div>
<div data-a={a}b></div>
<input {...a} bind:value={v} />
<p is="x">x</p>
<p xml:lang="en" a:b="c">x</p>
<img className="x" htmlFor="y" src="a" alt="" />
<div onClick={a} on-click="x" onclick="x()"></div>
<C a={a}b q="{a}" />
<textarea value={v}>x</textarea>
