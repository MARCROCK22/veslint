/* global defined_global, OTHER_GLOBAL, writable_global:writable, off_global:off */
/* exported exported_name */
defined_global;
defined_global(1);
writable_global = 1;
writable_global.some_property = defined_global;
off_global = OTHER_GLOBAL;
var exported_name = 1;
const { defined_global: renamed_global } = { defined_global };
type Alias = typeof defined_global;
