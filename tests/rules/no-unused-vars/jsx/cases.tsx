import React from 'react';
import { Used, Unused, lower } from './parts';
import * as Parts from './parts';
const Local = () => null, Other = () => null, obj = { Item: Local }, generic = <T,>(a: T) => null;
function Component({ a, b }: any) { return <Used a={a}><Parts.Item /><lower /><obj.Item /><Local<string> /></Used>; }
const fragment = <><Component /></>;
export const App = ({ onClick }: { onClick: any }, second: any) => <div onClick={(event) => {}} {...{ a: 1 }} />;
