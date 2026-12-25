export {};
declare const React: any;
declare const dynamic: string;
declare const properties: {integrity: string};
const valid = 'sha384-oqVuAfXRKap7fdgcCY5uykM6+R9GqQ8K/uxy9rx7HNQlGYl1kPzQho1wx4JwY8wC';
const short = 'sha384-abc';
let variable = 'sha384-abc';

export const reported = <>
	<script integrity="sha256" />
	<script integrity="sha256?a" />
	<script integrity="sha256-" />
	<script integrity="sha256-abc" />
	<script integrity="sha256-abc=" />
	<script integrity="sha256-abc===" />
	<script integrity="sha256-ab=c" />
	<script integrity="sha256-a.b" />
	<script integrity="sha256-é" />
	<script integrity="sha512-abc?a" />
	<script integrity="sha512-abc?é" />
	<script integrity="sha512-abc?a?b" />
	<script integrity="ed25519-abc" />
	<script integrity="sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU?" />
	<script integrity="sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU?&#x7f;" />
	<script integrity="sha256-47DEQpj8HBSa-_TImW-5JCeuQeRkm5NMpJWZG3hSuFUA" />
	<link integrity="md5-abc" />
	<link integrity="SHA256-abc" />
	<link integrity="-a ?b" />
	<link integrity="sha1-abc md5-abc" />
	<link integrity="sha1-abc sha256-abc	sha384-abc
		sha512-abc" />
	<script integrity={'sha256-abc'} />
	<script integrity={short} />
	<script integrity={`sha256-${'abc'}`} />
	<script integrity={dynamic ? 'sha256-abc' : 'sha256-abc'} />
	<script integrity="sha256-ab" integrity="sha256-abc" />
	<script {...properties} integrity="sha256-abc">a</script>
</>;

export const notReported = <>
	<script integrity="sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=" />
	<script integrity="sha256-47DEQpj8HBSa-_TImW-5JCeuQeRkm5NMpJWZG3hSuFU" />
	<script integrity="ed25519-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU==?a&amp;b" />
	<script integrity={valid} />
	<script integrity="" />
	<script integrity=" 	 " />
	<script integrity />
	<script integrity={dynamic} />
	<script integrity={variable} />
	<script integrity={1} />
	<script integrity={/* nothing */} />
	<script integrity="sha256-abc" integrity />
	<script integrity="sha256-abc" {...properties} />
	<script x:integrity="sha256-abc" />
	<Script integrity="sha256-abc" />
	<React.script integrity="sha256-abc" />
	<img integrity="sha256-abc" />
</>;
variable = 'a';
