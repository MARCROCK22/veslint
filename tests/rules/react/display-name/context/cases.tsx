import React, { createContext } from 'react';

const A = React.createContext();
const B = createContext();
B.displayName = 'B';
export const C = createContext(null);
let D;
D = createContext();
var E;
E = React.createContext();
E.displayName = 'E';
export { A, D };
