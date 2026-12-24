
(() => {
  const P = window.__probe = {ctx: [], samples: [], starts: [], worklets: 0, modules: [], resumes: 0, warns: [], gesture: 0};
  const Orig = window.AudioContext || window.webkitAudioContext;
  const oconn = AudioNode.prototype.connect;
  class T extends Orig {
    constructor(...a) {
      super(...a);
      const an = this.createAnalyser(); an.fftSize = 2048; oconn.call(an, this.destination);
      // 左右聲道分開量峰值（單一 AnalyserNode 會混成單聲道而低估）
      const sp = this.createChannelSplitter(2); oconn.call(an, sp);
      this.__ch2 = [0, 1].map(i => { const a = this.createAnalyser(); a.fftSize = 4096; oconn.call(sp, a, i); return a; });
      this.__an = an; P.ctx.push(this);
    }
  }
  window.AudioContext = T; if (window.webkitAudioContext) window.webkitAudioContext = T;
  AudioNode.prototype.connect = function (dest, ...r) {
    if (dest instanceof AudioDestinationNode && dest.context.__an && this !== dest.context.__an) return oconn.call(this, dest.context.__an, ...r);
    return oconn.call(this, dest, ...r);
  };
  const ost = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...a) { P.starts.push({t: performance.now(), dur: this.buffer ? this.buffer.duration : 0, state: this.context.state, rate: this.playbackRate.value}); return ost.apply(this, a); };
  if (window.AudioWorkletNode) { const W = window.AudioWorkletNode; window.AudioWorkletNode = class extends W { constructor(...a) { super(...a); P.worklets++; } }; }
  P.first = null;
  for (const ev of ['touchstart', 'pointerdown']) window.addEventListener(ev, () => { if (!P.first) P.first = {event: ev, states: P.ctx.map(c => c.state), activatedBefore: P.activated}; }, {capture: true});
  P.activated = null;
  const buf = new Float32Array(2048), buf2 = new Float32Array(4096);
  setInterval(() => {
    let rms = 0, peak = 0;
    for (const c of P.ctx) { c.__an.getFloatTimeDomainData(buf); let s = 0; for (const v of buf) s += v * v; for (const a of c.__ch2) { a.getFloatTimeDomainData(buf2); for (const v of buf2) peak = Math.max(peak, Math.abs(v)); } rms = Math.max(rms, Math.sqrt(s / buf.length)); }
    P.samples.push([performance.now(), rms, peak]); if (P.samples.length > 6000) P.samples.splice(0, 1000);
  }, 40);
})();
