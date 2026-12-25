// What the tests of the rule outside of its RuleTester cases check, one case after another.
export {};

// nodejs uses javascript.
export const case1 = 1;

// astérisque
// éast
// ast́
export const case2 = 2;

/* eslinté api */
/* globalé api */
// returné api
// > nodeé api
/**
 * @exampleé api
 */
export const case3 = 3;

// ast—json and ast😊api
export const case4 = 4;

// éhttps://example.com/api and éapplication/json
export const case5 = 5;

// astérisque
/** @param url - See {@link url}, {@link foo\}api}, and {@inheritdoc}.
 * @template [name=json],
 * api
 * @template {url}
 * api - Provides the api. */
export const case6 = 6;

// `json` api
export const case7 = 7;

// "json
export const case8 = 8;

// foo"json" output
export const case9 = 9;

// foo"json output
export const case10 = 10;

// `json output
export const case11 = 11;

// "`api" and json output.
export const case12 = 12;

// ci/cd pipeline and ui/ux polish.
// ci/cd.
// ui/ux.
// json/xml formats.
// api/css docs.
// http/https support.
// css/html docs.
// svg/png output.
// json/yaml files.
// tcp/udp sockets.
export const case13 = 13;

// utf8/json pairs.
// utf-8/json pairs.
// utf8/somethinglongerthananacronym stays masked.
export const case14 = 14;

// the api returns json and svg files.
export const case15 = 15;

// Use the api for optional chaining, like foo?.bar.
// Use api. json output follows.
// api: json is the response format.
// See [api] docs.
// api [docs](https://example.com) returns json.
// api [docs](https://example.com)
// api [docs](example.com)
// Use foo.bar() and json output.
// api [deprecated] endpoint.
// api [deprecated] (old) uses json.
// api [deprecated]. uses json.
// api [deprecated]
// api [json]
// docs: api [json]
// for api users, json responses are common.
// if api access fails, return json.
export const case16 = 16;

/*
These will throw RefinedGitHubApiError.

Usage:

import api from '../github-helpers/api.js';
api?.v3()
api?.v3
api?.[json]()
api.v3?.(json)
api['v3']()
api ['v3']()
api .v3()
api .v3
api. v3
api. json
api . v3
api . json
docs: api .v3
api [json].value
api [json][key]
api [json]()
docs: api [json].value
json['parse'](value)
- api.v3(json)
1. api.v3(json)
(api.v3(json))
value = api.v3(json)
if (api) return json
for (const api of values) return json
else if (api) return json
const user = await api.v3(`/users/${username}`);
const repositoryCommits = await api.v3('commits');
const data = await api.v4('{user(login: "user") {name}}');
api.v3(json) [docs](https://example.com)
*/
export const case17 = 17;

// api [json]()
// api [json](value)
// api [json] (value)
// api [docs](readme)
// api [docs](docs)
// API [json]()
// API [json](value)
// Api [json](value)
// Client [json](value)
// docs: API [json]()
// docs: API [json](value)
// value = api [json](value)
// (api [json](value))
// - api [json]()
// - api [json](value)
// 1. api [json]()
// 1. api [json](value)
export const case18 = 18;

// Install @scope/api and foo/json?raw.
// Use foo/json#raw and foo/json@beta.
// Use foo/api.
// Use eslint/css.
// Use api/json.
// ci/cd pipeline and ui/ux polish.
export const case19 = 19;

// api: json
// - api: json
// + api: json
// 1. api: json
// api: json # comment
// api: https://example.com/json
// {api: json}
// - {api: json}
// {api: {json: true}}
// api: { nested: { json: true } }
// api: json is prose.
export const case20 = 20;

// $ nodejs --version
// $ nodejs --version.
// > node json
// > nodejs --version
// > nodejs --version.
// - $ nodejs --version
// + $ nodejs --version
// 1. $ nodejs --version
// npm install json
// npm update json
// git log json
// npm install json is easy.
// npm install json is easy
// git status shows json.
// git status shows json
// > nodej json
// $50 api plan returns json.
// nodejs output uses json.
export const case21 = 21;

// [api]: https://example.com/json
// [json][api]
// [api docs][json]
// See ([api][json]) and nodejs.
// See [api][reference] and json output.
// See [api](https://example.com/json) and nodejs.
// See [api](https://example.com/json "json title") and json output.
// See [api][json][nodejs] and javascript.
// [api]: https://example.com/json (json title)
// [api]: https://example.com and json output.
// See [api] docs.
// api [docs](./setup)
// api [docs](/setup)
// api [docs](#setup)
// api [docs](../setup)
// api [docs](docs/setup)
export const case22 = 22;

/*
See [api](
The json response.
)
*/
export const case23 = 23;

/*
[api]:
json output.
*/
export const case24 = 24;

// " [api](x" json output )
// ` [api](x` json output )
export const case25 = 25;

// See [api](x json output).
export const case26 = 26;

// <api json="true">
// Use <api> and json output.
// x < y and <api json="true">
export const case27 = 27;

/*
<api
The json response.
>
*/
export const case28 = 28;

// " <api " json output >
export const case29 = 29;

// {api json prose}
export const case30 = 30;

/*
```js
nodejs --version
```
*/
export const case31 = 31;

/*
~~~js
`api
"json
~~~
The json output.
*/
export const case32 = 32;

/*
~~~js
console.log(
~~~
The json output.
*/
export const case33 = 33;

/**
	 * @param url - Requested url from the api.
	 * @param [options.url=https://example.com] - Configure the api.
	 * @param {{url: string}} settings - Configure the api.
	 * @property {url} options.url - The url value.
	 * @returns {url} Rendered {@link url|json} for the url.
	 * @throws {url} When the api returns json.
	 * @typedef {url} url - A json result.
	 * @callback url - Handles the API.
	 */
export const case34 = 34;

/**
	 * @type {url}
	 * @extends url
	 * @augments api
	 * @see api
	 */
export const case35 = 35;

/**
 * @private {api}
 * @protected {url}
 * @public {json}
 * @author nodejs
 * @version json
 * @since api
 */
export const case36 = 36;

/** {@link url json api} 
export const case37 = 37;

/**
 * @returns {@link api|json}
 * @return {@link api json output}
export const case38 = 38;

/** @param url - See the api. */
export const case39 = 39;

/*** @param url */
export const case40 = 40;

/** @see api is described here with json. */
export const case41 = 41;

/**
	 * @see {@link url|json}
	 * @see api - See the json output.
	 * @see api is described here with json.
	 */
export const case42 = 42;

/**
	 * @callback url - Handles the api.
	 * @class {url} url - Represents the api.
	 * @module {json} json - Exposes the api.
	 * @namespace {url} url - Groups the api.
	 * @template {url} url - Provides json values.
	 * @return {url} Returns json output.
	 * @yield {url} Yields json output.
	 * @exception {url} Handles the api.
	 * @see {@link url|json}
	 * @see api - See the json output.
	 */
export const case43 = 43;

/**
 * @type {
 * @returns json output
 * @see {@link url
 * @param value - The api.
 */
export const case44 = 44;

/**
Do something.

@example
nodejs --version

@returns json output
*/
export const case45 = 45;

/**
Do something.

@example
`api
"json

@returns json output
*/
export const case46 = 46;

/**
Do something.

@example
console.log(

@returns json output
*/
export const case47 = 47;

/*
The api returns json.
const data = await api.v3('commits');
*/
export const case48 = 48;

// sanitize(
//   html,
//   allowed
// )
export const case49 = 49;

// sanitize (
//   html,
//   allowed
// )
export const case50 = 50;

// api.v3(
//   html,
//   json
// )
export const case51 = 51;

// new Set([
//   json,
// ])
export const case52 = 52;

// value = sanitize(
//   html,
//   allowed
// )
export const case53 = 53;

// module.exports = sanitize(
//   html,
//   allowed
// )
export const case54 = 54;

// Note (api users
// should read json docs)
export const case55 = 55;

// const pattern = /(/;
// The html output uses json.
// const otherPattern = /(/
// The api output uses xml.
export const case56 = 56;

// const result = transform(
//   // )
//   json,
// )
// const other = transform(
//   /* ) */
//   api,
// )
export const case57 = 57;

/**
 * Set the margin to 2".
 * The json payload follows.
 */
export const case58 = 58;

/*
 * Use `code` and the 2" rule.
 * The json payload follows.
 */
export const case59 = 59;

/**
 * The json payload follows to the 2".
 */
export const case60 = 60;

/**
 * Set the margin to 2".
 */
export const case61 = 61;

/*
 * Press the ` key.
 * The json payload follows.
 */
export const case62 = 62;

/**
 * Say "hello
 * json world".
 */
export const case63 = 63;

//github
export const case64 = 64;

// ``a`b`` github
export const case65 = 65;

// nodejs#a/b
export const case66 = 66;

// <a!b> </b> github
export const case67 = 67;

/*
Say "hello
const x = 1;
github" nodejs
*/
export const case68 = 68;

// "github: nodejs
export const case69 = 69;
// Each term where a line, a word or punctuation starts: API, (api), api's, «api», api!
// Matches of more than one word: stack overflow, stackoverflow, vs code, vscode, you tube, mac os, mac os x, os x, macosx, macos.
export const terms1 = 1;
// mac os x
export const terms2 = 1;
// os x and mac os
export const terms3 = 1;
// Optional parts: eslint.js, grunt.js, gulp.js
export const terms4 = 1;
// gulp.js
export const terms5 = 1;
// reactjs and react.js, not react
export const terms6 = 1;
// vue, vuejs and vue.js
export const terms7 = 1;
// twitchtv
export const terms8 = 1;
// webassembly or wasm
export const terms9 = 1;
// utf8 and utf-8
export const terms10 = 1;
// An application, not an Application, and application/json
export const terms11 = 1;
// Many applications
export const terms12 = 1;
// Kelvin and long s: gitHub, ſql, linuK, dockeR, KuberneteS
export const terms13 = 1;
// 𝒳api and api𝒳, 😀api😀
export const terms14 = 1;
/* stack
overflow */
export const terms15 = 1;
/* foo.stack
overflow */
export const terms16 = 1;

// Paths and members: ./api, api/, a/api/b, api/x.ts, a.api, api.x, api_x, x_api, \api, api\, -api, api-, api(
export const paths1 = 1;
// See /api/ and api/é.é and api/a.b
export const paths2 = 1;
// a?.api, api?.a, a[api], api[a], ?.[api]
export const paths3 = 1;
// The value foo .api
export const paths4 = 1;
// The value foo. api .bar and then
export const paths5 = 1;
// The value foo . api
export const paths6 = 1;
// The [api] [x].y
export const paths7 = 1;
// Then api [x] [y]
export const paths8 = 1;
// Then api . x (y)
export const paths9 = 1;
// the api$ and $api

/* global api */
/* globals api */
/* exported api */
export const directives1 = 1;
/* eslint-foo api */
/* globalapi json */
/*! api */
/***** api *****/
/**api*/
/**/
//
////api
//// the api
export const directives2 = 1;

/**
 * @param {api} api The api.
 * @param api - The api.
 * @param [api=json] the api
 * @param {{api: json}} [json] the api
 * @returns {api} the api
 * @returns the api
 * @type {api}
 * @type api
 * @type
 * @see api
 * @see api the api
 * @see {@link api the api}
 * @see {@link api|the api}
 * @see {@link api} the api
 * @see api - the api
 * @template api
 * @template api, json the api
 * @template {api} json the api
 * @template {api} [json=url], css, the api
 * @author the api
 * @author
 * @since api
 * @deprecated the api
 * @Param! api the api
 * @api the api
 * @API api
 */
export const jsdoc1 = 1;
/** {@link api} {@linkcode api|json} {@tutorial "api json" the url} {@inheritdoc} {@LINK api} { @link api json } {@links api} */
export const jsdoc2 = 1;
/** {@link
 * api json} the url */
export const jsdoc3 = 1;
/**
 * @param {api
 * the json
 */
export const jsdoc4 = 1;
/**
 * @param
 *   {api} the json
 * @param "api
 * @param name
 *   {css} the url
 */
export const jsdoc5 = 1;
/*
 * @param api the json
 */
export const jsdoc6 = 1;
/**
 * @example
 * api
 *
 * @returns json
 * @example api
 */
export const jsdoc7 = 1;

/*
~~~
api
~~~~ json
the api
*/
export const fences1 = 1;
/*
```
~~~
json
```
the api
```
json */
export const fences2 = 1;
/*
*
```
api
```
the json
*/
export const fences3 = 1;

// api.example.com, (json.org), www.api, WWW.api, x+api://json, image/json, IMAGE/svg, text/html+api
export const urls1 = 1;
// api.js json.ts a.api.b https://api.com/json).
export const urls2 = 1;
// @api/json, @api/json/x, api/json/css, api/, /api, api//json, api/json!, api/json, api#a/b, @a@b/api
export const urls3 = 1;
// <api>, <api/>, </api>, <api json>, <api-json:x>, <1api>, < api>, <api
export const tags1 = 1;
// <a href="api"> the api </a>
export const tags2 = 1;

// foo(api, // (
// json)
// the json
export const depth1 = 1;
// foo(

// the json
export const depth2 = 1;
// foo(
  // the json
// )
// the url
export const depth3 = 1;
// foo(
/* the json */
// the url
export const depth4 = 1;
/*
foo(
  api,
  json
)
the url
*/
export const depth5 = 1;
/*
foo(
```
json
```
the url
*/
export const depth6 = 1;
/* the url; */ /* a => api */ /* {api: json}, */ /* 'api': "json", */ /* default: api */ /* case api: */ /* do { api */ /* else */ /* else api */
export const code1 = 1;
/* api: {json} */ /* api: [json] */ /* api: a/b.json, */ /* api json: url */ /* api: json is */ /* api: http://json */ /* api: ftp://json */
export const code2 = 1;
