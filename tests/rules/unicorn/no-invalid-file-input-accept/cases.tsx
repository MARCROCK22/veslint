export {};
declare const React: any;
declare const dynamic: string;
declare const properties: {accept: string};
declare function read(): string;
const extension = '.PNG';
const file = 'file';
let variable = '.PNG';

// Normalized, with a fix.
export const normalized = <>
	<input type="file" accept="png" />
	<input type="file" accept=".PNG" />
	<input type="FILE" accept=".png,.jpg" />
	<input type="file" accept=".png , .jpg" />
	<input type="file" accept=" .png" />
	<input type="file" accept='.PNG' />
	<input type="file" accept=".png, PNG, .Png" />
	<input type="file" accept="image/jpg" />
	<input type="file" accept="IMAGE/*" />
	<input type="file" accept="image/svg, image/x-icon, application/x-zip-compressed, Application/X-Rar-Compressed" />
	<input type="file" accept="text/html; charset=utf-8" />
	<input type="file" accept="text/html ;charset=utf-8" />
	<input type="file" accept=".É, .İ" />
	<input type="file" accept="&#46;PNG" />
	<input type="file" accept=".A&amp;B" />
	<input type="file" accept='.A&#39;B"' />
	<input type="file" accept=".A&quot;B'" />
	<input type="file" accept=".png,
		.jpg" />
	<input accept=".PNG" type="file" />
	<input type={'file'} accept=".PNG" />
	<input type={file} accept=".PNG" />
	<input type={`file`} accept=".PNG" multiple />
	<input {...properties} type="file" accept=".PNG" />
	<input type="text" type="file" accept=".jpg" accept=".PNG" />
</>;

// Normalized, without a fix.
export const expressions = <>
	<input type="file" accept={'.PNG'} />
	<input type="file" accept={extension} />
	<input type="file" accept={`.PNG`} />
	<input type="file" accept={'.PNG' as string} />
	<input type="file" accept={['.PNG', '.jpg'].join(',')} />
</>;

// Invalid.
export const invalid = <>
	<input type="file" accept />
	<input type="file" accept="" />
	<input type="file" accept={''} />
	<input type="file" accept=".png," />
	<input type="file" accept=".png,,.jpg" />
	<input type="file" accept="." />
	<input type="file" accept=".p ng" />
	<input type="file" accept="*" />
	<input type="file" accept=".*" />
	<input type="file" accept=".a/b" />
	<input type="file" accept=".${a}" />
	<input type="file" accept="{a}" />
	<input type="file" accept="text/*" />
	<input type="file" accept="*/*" />
	<input type="file" accept="image/*, image/*x" />
	<input type="file" accept="image/" />
	<input type="file" accept="/png" />
	<input type="file" accept="image /png" />
	<input type="file" accept="image/p ng" />
	<input type="file" accept="image/png/a" />
	<input type="file" accept="imagé/png" />
	<input type="file" accept="image/;a" />
	<input type="file" accept="image;a/png" />
</>;

// Dynamic.
export const dynamicValues = <>
	<input type="file" accept={dynamic} />
	<input type="file" accept={variable} />
	<input type="file" accept={read()} />
	<input type="file" accept={1} />
	<input type="file" accept={undefined} />
	<input type="file" accept={/* nothing */} />
	<input type="file" accept=<b>a</b> />
	<input type="file" accept={dynamic ? '.png' : '.jpg'} />
	<input type="file" accept={dynamic ? '.PNG' : '.PNG'} />
</>;

// Not reported.
export const notReported = <>
	<input type="file" />
	<input type="file" accept=".png" />
	<input type="file" accept=".png, .tar.gz, image/png, audio/*" />
	<input type="file" accept="..a" />
	<input type="file" accept="image/svg+xml, application/vnd.ms-excel" />
	<input type="file" accept={'.png'} />
	<input type="text" accept=".PNG" />
	<input type={dynamic} accept=".PNG" />
	<input type accept=".PNG" />
	<input accept=".PNG" />
	<input type="file" accept=".PNG" {...properties} />
	<input {...{type: 'file'}} accept=".PNG" />
	<input type="file" x:accept=".PNG" />
	<Input type="file" accept=".PNG" />
	<React.input type="file" accept=".PNG" />
</>;
variable = 'a';
