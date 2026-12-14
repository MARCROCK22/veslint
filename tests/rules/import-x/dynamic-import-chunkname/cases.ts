// import-x/dynamic-import-chunkname: a dynamic import names its chunk.
import('a');
import(/* webpackChunkName: "a" */ 'a');
import(// webpackChunkName: "a"
  'a');
import(/*webpackChunkName: "a"*/ 'a');
import(/* webpackChunkName: a */ 'a');
import(/* webpackChunkName: undefined */ 'a');
import(/* webpackChunkName: "a", webpackPrefetch: true */ 'a');
import(/* webpackChunkName: "a", webpackPrefetch: 1.5 */ 'a');
import(/* webpackChunkName: "a" webpackPrefetch: true */ 'a');
import(/* webpackMode: "eager" */ 'a');
import(/* webpackMode: "eager", webpackChunkName: "a" */ 'a');
import(/* webpackChunkName: "a" */ /* webpackMode: "eager" */ 'a');
import(/* webpackInclude: /\.json$/, webpackChunkName: "a-[request]" */ 'a');
import(/* webpackInclude: /(/, webpackChunkName: "a" */ 'a');
import(/* webpackExports: ["x", "y"], webpackChunkName: 'a b' */ 'a');
import(/* webpackFetchPriority: "high" */ 'a');
import(/* webpackFetchPriority: high() */ 'a');
import(/* webpackFetchPriority: "a" + 1, webpackChunkName: `b` */ 'a');
import(/* webpackChunkName: "a // b" */ 'a');
import(/* webpackChunkName: "a", // b */ 'a');
import(/* some comment */ 'a');
import(/*  */ 'a');
import(/* webpackIgnore: true */ 'a');
import((/* webpackChunkName: "a" */ 'a'));
export {};
