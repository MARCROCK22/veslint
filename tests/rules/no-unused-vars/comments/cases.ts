/* exported exportedByComment, exportedFunction */
/* global usedGlobal, unusedGlobal, unusedGlobal2: writable, console:off */
/* global unusedGlobal, Array */ /* globals writtenGlobal: writable */
var exportedByComment = 1;
function exportedFunction() {}
usedGlobal;
writtenGlobal = 1;
var notExported = 1;
{ let exportedByComment; }
