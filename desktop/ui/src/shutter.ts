// A capture's sound [CaptureSound]: made here, the Mac's being Apple's own. Two short clicks, a shutter opening and closing.

/** How loud each instant of it is, from -1 to 1, at `rate` a second. */
export function shutterWave(rate: number): Float32Array<ArrayBuffer> {
  const out = new Float32Array(Math.round(rate * 0.16));
  let seed = 7, low = 0;
  for (let i = 0; i < out.length; i++) {
    const at = i / rate;
    seed = (seed * 16807) % 2147483647;
    // Noise with its lowest part gone, as a click has.
    const noise = (seed / 2147483647) * 2 - 1;
    low += 0.18 * (noise - low);
    const click = (from: number, loud: number, fades: number) => (at < from ? 0 : loud * Math.min(1, (at - from) / 0.0008) * Math.exp(-(at - from) / fades));
    out[i] = (noise - low) * (click(0, 0.42, 0.007) + click(0.065, 0.55, 0.014)) * Math.min(1, (0.16 - at) / 0.02);
  }
  return out;
}

let context: AudioContext | undefined;
export function shutter() {
  if (typeof AudioContext === "undefined") return;
  context ??= new AudioContext();
  const wave = shutterWave(context.sampleRate), buffer = context.createBuffer(1, wave.length, context.sampleRate), source = context.createBufferSource();
  buffer.copyToChannel(wave, 0);
  source.buffer = buffer;
  source.connect(context.destination);
  // The output isn't held between two captures.
  source.onended = () => void context?.suspend();
  void context.resume().then(() => source.start());
}
