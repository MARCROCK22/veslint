declare const context: any, canvas: any, object: any, loadImage: any;
context.drawImage(loadImage(canvas.toDataURL()), 0, 0);
context.drawImage((await loadImage(canvas.toDataURL())), 0, 0);
context.drawImage(await await loadImage(canvas.toDataURL()));
context.drawImage(loadImage(object.sourceCanvas.toDataURL('image/png')));
context.drawImage(loadImage(object['canvas'].toDataURL()));
context.drawImage(loadImage(object.canvas.a.toDataURL()));
context.drawImage(loadImage(offscreenCANVAS.toDataURL(), 1));
context.drawImage(loadImage(canvas!.toDataURL()));
context.drawImage(loadImage(canvas.toDataURL()) as any);
context.drawImage(loadImage());
context.drawImage(loadImage?.(canvas.toDataURL()));
context.drawImage(object.loadImage(canvas.toDataURL()));
context.drawImage();
context.drawImage(...loadImage(canvas.toDataURL()));
context.putImageData(context.getImageData(0, 0, 1, 1), 0, 0);
context.putImageData(await context.getImageData(0, 0, 1, 1), 0, 0);
context.putImageData(loadImage(canvas.toDataURL()), 0, 0);
context.drawImage(context.getImageData(0, 0, 1, 1), 0, 0);
context['putImageData'](context.getImageData(0, 0, 1, 1), 0, 0);
{
  const image = await loadImage(canvas.toDataURL());
  context.drawImage(image);
}
{
  const image = loadImage(canvas.toDataURL()), data = context.getImageData(0, 0, 1, 1);
  context.drawImage(await image);
  context.putImageData(data, 0, 0);
}
{
  const { image } = loadImage(canvas.toDataURL());
  context.drawImage(image);
}
{
  const image = loadImage(canvas.toDataURL());
  context.drawImage(image);
  context.drawImage(image);
}
{
  const image: any = loadImage(canvas.toDataURL());
  const draw = () => context.drawImage(image);
}
{
  const draw = () => context.drawImage(image);
  const image = loadImage(canvas.toDataURL());
}
