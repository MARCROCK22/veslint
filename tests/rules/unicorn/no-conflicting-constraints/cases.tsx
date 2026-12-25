export {};
declare const React: any;
declare const dynamic: string;
declare const properties: {max: number};
const maximum = 1;
let variable = 1;

export const reported = <>
	<input type="number" min="2" max="1" />
	<input type="range" min={2} max={1} />
	<input type="NUMBER" min={2} max={maximum} />
	<input type={'number'} min="-.5" max="-1.5e0" />
	<input type="number" min="1e2" max="1E+1" />
	<input type="number" min={1e21} max={1e20} />
	<input type="number" min={0.2} max={'0.1'} />
	<input type="number" max="1" min="2" step="1" />
	<input type="number" min={2} max={dynamic ? 1 : 1} />
	<input type="number" min={2} max={(1 as number)} />
	<input minLength="2" maxLength="1" />
	<input type="" minLength={2} maxLength={1} />
	<input type="text" minLength={2} maxLength={1} />
	<input type="Search" minLength="02" maxLength="1" />
	<input type="url" minLength={2} maxLength={1} min={1} max={2} />
	<input type="tel" minLength={2} maxLength={1} />
	<input type="email" minLength={2} maxLength={1} />
	<input type="password" minLength={2} maxLength={1} />
	<textarea minLength={2} maxLength={1}>é</textarea>
	<textarea minLength={2} maxLength={1} type={dynamic} />
</>;

export const notReported = <>
	<input type="number" min="1" max="2" />
	<input type="number" min="1" max="1" />
	<input type="number" min="0" max={-0} />
	<input type="number" min="2" />
	<input type="number" max="1" />
	<input type="number" min="2" max />
	<input type="number" min="2" max="" />
	<input type="number" min="2" max="1px" />
	<input type="number" min="2" max="1." />
	<input type="number" min="2" max="+1" />
	<input type="number" min="2" max=" 1" />
	<input type="number" min="2" max="1e" />
	<input type="number" min="2" max="." />
	<input type="number" min="1e999" max="1" />
	<input type="number" min={Infinity} max={1} />
	<input type="number" min={2} max={variable} />
	<input type="number" min={2} max={true} />
	<input type="number" min={2} max={/* nothing */} />
	<input type="number" min={2} max={1} max={1} />
	<input type="number" min={2} max={1} {...properties} />
	<input type="number" min={2} x:max={1} />
	<input type="number" minLength={2} maxLength={1} />
	<input type="number" minlength={2} maxlength={1} />
	<input type="text" min={2} max={1} />
	<input type="text" minLength={2} maxLength={1.5} />
	<input type="text" minLength={-1} maxLength={-2} />
	<input type="text" minLength="9007199254740993" maxLength="1" />
	<input type="text" type="text" minLength={2} maxLength={1} />
	<input type={dynamic} min={2} max={1} />
	<input type min={2} max={1} />
	<input type={1} minLength={2} maxLength={1} />
	<input type="date" min="2020-02-02" max="2020-01-01" />
	<textarea min={2} max={1} />
	<Input type="number" min={2} max={1} />
	<React.input type="number" min={2} max={1} />
</>;
variable = 2;
