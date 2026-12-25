<script>
	let { a } = $props();
</script>
<label>x</label>
<label for="b">x</label>
<label><input /></label>
<label>{#if a}<input />{/if}</label>
<label><slot /></label>
<label>{@render a()}</label>
<label><a.b /></label>
<button></button>
<button aria-label="x"></button>
<button title=""></button>
<button>{a}</button>
<a href="/"></a>
<a href="/"><img src="a" alt="x" /></a>
<a href="/"><img src="a" alt="" /></a>
<a href="javascript:void(0)">x</a>
<a href="">x</a>
<a href="#">x</a>
<a href="#main">x</a>
<a id="x">x</a>
<a name="">x</a>
<h1></h1>
<h2>{a}</h2>
<h3 aria-hidden="true"></h3>
<figure><figcaption>x</figcaption></figure>
<figure><div><figcaption>x</figcaption></div></figure>
<figure><p>a</p><figcaption>x</figcaption><p>b</p></figure>
<svg><title>x</title></svg>
<div tabindex="0"></div>
<div tabindex="1"></div>
<div tabindex={0}></div>
<div tabindex="-1"></div>
<div aria-activedescendant="x"></div>
<div aria-hidden="maybe"></div>
<div aria-level="x"></div>
<div aria-live="loud"></div>
<div aria-relevant="additions nope"></div>
<div aria-valuemax="1.5a"></div>
<iframe src="a"></iframe>
<iframe src="a" title="x"></iframe>
<html lang="en"></html>
<button accesskey="x">x</button>
<button tabindex="0" aria-disabled="yes">x</button>
<input type="image" />
<input autocomplete="nope" />
<input autocomplete="section-x shipping tel" />
<object data="a"></object>
<scope></scope>
<td scope="col">x</td>
