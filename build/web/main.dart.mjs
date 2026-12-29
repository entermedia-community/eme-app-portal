// Compiles a dart2wasm-generated main module from `source` which can then
// be instantiated via the `instantiate` method.
//
// `source` needs to be a `Response` object (or promise thereof) e.g. created
// via the `fetch()` JS API.
export async function compileStreaming(source) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(
      await _compileStreaming(source, builtins), builtins);
}

// Compiles a dart2wasm-generated wasm module from `bytes` which is then
// instantiable via the `instantiate` method.
export async function compile(bytes) {
  const builtins = {builtins: ['js-string'], importedStringConstants: ''};
  return new CompiledApp(await WebAssembly.compile(bytes, builtins), builtins);
}

let _isCompileStreamingSupported;
async function _compileStreaming(source, builtins) {
  _isCompileStreamingSupported ??= WebAssembly.compileStreaming(
    new Response(
      new Uint8Array([0,97,115,109,1,0,0,0,1,4,1,96,0,0,2,23,1,14,119,97,115,109,58,106,115,45,115,116,114,105,110,103,4,99,97,115,116,0,0]),
      {headers: {'Content-Type': 'application/wasm'}},
    ),
    builtins,
  ).then(() => false, (e) => e instanceof WebAssembly.CompileError);
  if (await _isCompileStreamingSupported) {
    return WebAssembly.compileStreaming(source, builtins);
  }
  return WebAssembly.compile(await (await source).arrayBuffer(), builtins);
}

class CompiledApp {
  constructor(module, builtins) {
    this.module = module;
    this.builtins = builtins;
  }

  // The second argument is an options object containing:
  // `loadDeferredModules` is a JS function that takes an array of module names
  //   matching wasm files produced by the dart2wasm compiler. It also takes a
  //   callback that should be invoked for each loaded module with 2 arguments:
  //   (1) the module name, (2) the loaded module in a format supported by
  //   `WebAssembly.compile` or `WebAssembly.compileStreaming`. The callback
  //   returns a Promise that resolves when the module is instantiated.
  //   loadDeferredModules should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  // `loadDeferredId` is a JS function that takes load ID produced by the
  //   compiler when the `use-load-ids` option is passed. Each load ID maps to
  //   one or more wasm files as specified in the emitted JSON file. It also
  //   takes a callback that should be invoked for each loaded module with 2
  //   arguments: (1) the module name, (2) the loaded module in a format
  //   supported by `WebAssembly.compile` or `WebAssembly.compileStreaming`.
  //   The callback returns a Promise that resolves when the module is
  //   instantiated.
  //   loadDeferredId should return a Promise that resolves when all the
  //   modules have been loaded and the callback promises have resolved.
  async instantiate(additionalImports, {loadDeferredModules, loadDeferredId} = {}) {
    let dartInstance;

    // Prints to the console
    function printToConsole(value) {
      if (typeof dartPrint == "function") {
        dartPrint(value);
        return;
      }
      if (typeof console == "object" && typeof console.log != "undefined") {
        console.log(value);
        return;
      }
      if (typeof print == "function") {
        print(value);
        return;
      }

      throw "Unable to print message: " + value;
    }

    // A special symbol attached to functions that wrap Dart functions.
    const jsWrappedDartFunctionSymbol = Symbol("JSWrappedDartFunction");

    function finalizeWrapper(dartFunction, wrapped) {
      wrapped.dartFunction = dartFunction;
      wrapped[jsWrappedDartFunctionSymbol] = true;
      return wrapped;
    }

    // Imports
    const dart2wasm = {
            AB: x0 => new Int16Array(x0),
      AC: (o, start, length) => new Uint8Array(o.buffer, o.byteOffset + start, length),
      AD: (x0,x1,x2) => x0.addEventListener(x1,x2),
      AE: (p, s, f) => p.then(s, (e) => f(e, e === undefined)),
      AF: x0 => x0.pressure,
      AG: (x0,x1) => x0.go(x1),
      AH: x0 => x0.clipboard,
      AI: x0 => x0.id,
      AJ: () => {
        return typeof process != "undefined" &&
               Object.prototype.toString.call(process) == "[object process]" &&
               process.platform == "win32"
      },
      AK: x0 => x0.name,
      AL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      AM: (x0,x1,x2,x3,x4,x5) => x0.importKey(x1,x2,x3,x4,x5),
      AN: () => globalThis.firebase_auth.browserLocalPersistence,
      AO: x0 => x0.href,
      B: s => printToConsole(s),
      BB: x0 => new Uint16Array(x0),
      BC: (o, start, length) => new Int8Array(o.buffer, o.byteOffset + start, length),
      BD: (x0,x1,x2) => x0.setAttribute(x1,x2),
      BE: (o, i) => o[i],
      BF: x0 => x0.tiltY,
      BG: (x0,x1) => x0.querySelectorAll(x1),
      BH: (x0,x1) => x0.writeText(x1),
      BI: x0 => x0.offsetHeight,
      BJ: () => {
        // On browsers return `globalThis.location.href`
        if (globalThis.location != null) {
          return globalThis.location.href;
        }
        return null;
      },
      BK: x0 => x0.repetitionCount,
      BL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      BM: (x0,x1,x2,x3,x4) => x0.wrapKey(x1,x2,x3,x4),
      BN: () => globalThis.firebase_auth.indexedDBLocalPersistence,
      BO: x0 => x0.extraAssets,
      C: Function.prototype.call.bind(Number.prototype.toString),
      CB: x0 => new Int32Array(x0),
      CC: (x0,x1) => x0.querySelector(x1),
      CD: (x0,x1) => x0.closest(x1),
      CE: o => o.length,
      CF: x0 => x0.tiltX,
      CG: (x0,x1) => x0.requestAnimationFrame(x1),
      CH: x0 => x0.unlock(),
      CI: x0 => x0.offsetWidth,
      CJ: () => new XMLHttpRequest(),
      CK: x0 => x0.frameCount,
      CL: x0 => x0.send(),
      CM: (x0,x1,x2,x3) => x0.decrypt(x1,x2,x3),
      CN: x0 => x0.providerId,
      CO: x0 => x0.fontManifest,
      D: Function.prototype.call.bind(BigInt.prototype.toString),
      DB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      DC: (x0,x1) => x0.item(x1),
      DD: (ms, c) =>
      setTimeout(() => dartInstance.exports.$invokeCallback(c),ms),
      DE: o => {
        if (o === undefined) return 1;
        var type = typeof o;
        if (type === 'boolean') return 2;
        if (type === 'number') return 3;
        if (type === 'string') return 4;
        if (o instanceof Array) return 5;
        if (ArrayBuffer.isView(o)) {
          if (o instanceof Int8Array) return 6;
          if (o instanceof Uint8Array) return 7;
          if (o instanceof Uint8ClampedArray) return 8;
          if (o instanceof Int16Array) return 9;
          if (o instanceof Uint16Array) return 10;
          if (o instanceof Int32Array) return 11;
          if (o instanceof Uint32Array) return 12;
          if (o instanceof Float32Array) return 13;
          if (o instanceof Float64Array) return 14;
          if (o instanceof DataView) return 15;
        }
        if (o instanceof ArrayBuffer) return 16;
        // Feature check for `SharedArrayBuffer` before doing a type-check.
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
            return 17;
        }
        if (o instanceof Promise) return 18;
        return 19;
      },
      DF: x0 => x0.pointerType,
      DG: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      DH: (x0,x1) => x0.lock(x1),
      DI: x0 => x0.stopPropagation(),
      DJ: (x0,x1,x2) => x0.open(x1,x2),
      DK: x0 => x0.selectedTrack,
      DL: x0 => x0.status,
      DM: x0 => x0.message,
      DN: x0 => x0.uid,
      DO: x0 => x0.assetManifest,
      E: (exn) => {
        let stackString = exn.toString();
        let frames = stackString.split('\n');
        let drop = 4;
        if (frames[0].startsWith('Error')) {
            drop += 1;
        }
        return frames.slice(drop).join('\n');
      },
      EB: x0 => new Uint32Array(x0),
      EC: x0 => x0.length,
      ED: (handle) => clearTimeout(handle),
      EE: x0 => x0.language,
      EF: x0 => x0.pointerId,
      EG: x0 => x0.now(),
      EH: x0 => x0.orientation,
      EI: x0 => x0.disabled,
      EJ: (x0,x1) => x0.send(x1),
      EK: x0 => x0.completed,
      EL: x0 => x0.response,
      EM: x0 => x0.code,
      EN: x0 => x0.providerData,
      EO: x0 => x0.buildConfig,
      F: () => new Error().stack,
      FB: x0 => new Float32Array(x0),
      FC: (x0,x1) => x0.querySelectorAll(x1),
      FD: x0 => x0.maxTouchPoints,
      FE: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      FF: x0 => x0.getCoalescedEvents(),
      FG: x0 => x0.performance,
      FH: (x0,x1) => x0.querySelector(x1),
      FI: (x0,x1) => { x0.min = x1 },
      FJ: x0 => x0.send(),
      FK: x0 => x0.ready,
      FL: (x0,x1,x2) => x0.setRequestHeader(x1,x2),
      FM: x0 => globalThis.firebase_messaging.unregister(x0),
      FN: x0 => x0.tenantId,
      FO: x0 => x0.length,
      G: s => JSON.stringify(s),
      GB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      GC: (x0,x1) => x0.getAttribute(x1),
      GD: x0 => x0.platform,
      GE: () => globalThis.window.FinalizationRegistry,
      GF: s => s.trimLeft(),
      GG: (d, digits) => d.toFixed(digits),
      GH: (x0,x1) => { x0.title = x1 },
      GI: (x0,x1) => { x0.max = x1 },
      GJ: x0 => x0.abort(),
      GK: x0 => x0.tracks,
      GL: (x0,x1) => { x0.responseType = x1 },
      GM: x0 => x0.link,
      GN: x0 => x0.refreshToken,
      GO: x0 => x0.getReader(),
      H: Function.prototype.call.bind(Number.prototype.toString),
      HB: x0 => new Float64Array(x0),
      HC: x0 => x0.remove(),
      HD: s => new Date(s * 1000).getTimezoneOffset() * 60,
      HE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      HF: s => s.toUpperCase(),
      HG: x0 => x0.maxHeight,
      HH: (x0,x1) => x0.vibrate(x1),
      HI: (x0,x1) => { x0.disabled = x1 },
      HJ: x0 => x0.upload,
      HK: () => globalThis.window.ImageDecoder,
      HL: () => new XMLHttpRequest(),
      HM: x0 => x0.analyticsLabel,
      HN: x0 => x0.photoURL,
      HO: x0 => x0.value,
      I: Function.prototype.call.bind(String.prototype.indexOf),
      IB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF64ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      IC: (x0,x1) => x0.appendChild(x1),
      ID: Date.now,
      IE: x0 => new window.FinalizationRegistry(x0),
      IF: (x0,x1) => x0[x1],
      IG: x0 => x0.maxWidth,
      IH: x0 => x0.arrayBuffer(),
      II: (x0,x1) => { x0.scrollLeft = x1 },
      IJ: x0 => x0.readyState,
      IK: (o, p) => p in o,
      IL: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      IM: x0 => x0.image,
      IN: x0 => x0.phoneNumber,
      IO: x0 => x0.done,
      J: (s, p, i) => s.lastIndexOf(p, i),
      JB: x0 => new ArrayBuffer(x0),
      JC: (x0,x1) => x0.append(x1),
      JD: (x0,x1) => x0.contains(x1),
      JE: (x0,x1) => x0.unregister(x1),
      JF: x0 => x0.length,
      JG: x0 => x0.minHeight,
      JH: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof ArrayBuffer) return 1;
        if (globalThis.SharedArrayBuffer !== undefined &&
            o instanceof SharedArrayBuffer) {
          return 2;
        }
        return 3;
      },
      JI: (x0,x1) => { x0.spellcheck = x1 },
      JJ: x0 => x0.responseURL,
      JK: x0 => x0.groups,
      JL: (x0,x1,x2,x3) => ({userid: x0,keyid: x1,alg: x2,privateKey: x3}),
      JM: x0 => x0.body,
      JN: x0 => x0.lastSignInTime,
      JO: x0 => x0.read(),
      K: (exn) => {
        if (exn instanceof Error) {
          return exn.stack;
        } else {
          return null;
        }
      },
      KB: (x0,x1,x2) => new Uint8Array(x0,x1,x2),
      KC: (x0,x1,x2,x3) => x0.setProperty(x1,x2,x3),
      KD: (decoder, codeUnits) => decoder.decode(codeUnits),
      KE: x0 => x0.preventDefault(),
      KF: (x0,x1) => x0.exec(x1),
      KG: x0 => x0.minWidth,
      KH: x0 => x0.status,
      KI: (x0,x1) => { x0.disabled = x1 },
      KJ: x0 => x0.statusText,
      KK: x0 => ({type: x0}),
      KL: (x0,x1,x2) => x0.put(x1,x2),
      KM: x0 => x0.title,
      KN: x0 => x0.creationTime,
      KO: x0 => x0.body,
      L: o => o === undefined,
      LB: (x0,x1,x2) => new DataView(x0,x1,x2),
      LC: x0 => x0.style,
      LD: () => new TextDecoder("utf-8", {fatal: true}),
      LE: x0 => x0.parent,
      LF: x0 => x0.index,
      LG: (x0,x1) => x0.removeProperty(x1),
      LH: (x0,x1) => x0.fetch(x1),
      LI: (x0,x1) => x0.getRandomValues(x1),
      LJ: x0 => x0.getAllResponseHeaders(),
      LK: (x0,x1) => new Blob(x0,x1),
      LL: (x0,x1,x2) => x0.exportKey(x1,x2),
      LM: x0 => x0.fcmOptions,
      LN: x0 => x0.metadata,
      LO: (x0,x1) => new OffscreenCanvas(x0,x1),
      M: o => String(o),
      MB: (o, p) => o[p],
      MC: x0 => x0.debugShowSemanticsNodes,
      MD: () => new TextDecoder("utf-8", {fatal: false}),
      ME: x0 => x0.timeStamp,
      MF: x0 => x0.pop(),
      MG: (x0,x1) => x0.add(x1),
      MH: x0 => x0.content,
      MI: () => globalThis.crypto,
      MJ: x0 => x0.status,
      MK: x0 => globalThis.URL.createObjectURL(x0),
      ML: (x0,x1,x2,x3) => x0.generateKey(x1,x2,x3),
      MM: x0 => x0.notification,
      MN: x0 => x0.isAnonymous,
      MO: x0 => x0.assetBase,
      N: (c) =>
      queueMicrotask(() => dartInstance.exports.$invokeCallback(c)),
      NB: (o) => new DataView(o.buffer, o.byteOffset, o.byteLength),
      NC: o => o,
      ND: (a, i, v) => a[i] = v,
      NE: (x0,x1) => x0.hasAttribute(x1),
      NF: x0 => x0.flags,
      NG: x0 => x0.data,
      NH: x0 => x0.document,
      NI: l => new DataView(new ArrayBuffer(l)),
      NJ: x0 => x0.response,
      NK: x0 => x0.click(),
      NL: x0 => x0.publicKey,
      NM: x0 => x0.messageId,
      NN: x0 => x0.emailVerified,
      NO: x0 => x0.loader,
      O: (x0,x1) => x0.didCreateEngineInitializer(x1),
      OB: Function.prototype.call.bind(Object.getOwnPropertyDescriptor(DataView.prototype, 'byteLength').get),
      OC: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'boolean') return 1;
        return 2;
      },
      OD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI8ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      OE: x0 => x0.type,
      OF: (a, s) => a.join(s),
      OG: (x0,x1) => x0.removeAttribute(x1),
      OH: () => typeof dartUseDateNowForTicks !== "undefined",
      OI: (a, i) => a.splice(i, 1),
      OJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      OK: x0 => globalThis.URL.revokeObjectURL(x0),
      OL: x0 => x0.privateKey,
      OM: x0 => x0.from,
      ON: x0 => x0.email,
      OO: () => globalThis._flutter,
      P: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      PB: o => o.byteOffset,
      PC: (x0,x1) => x0.warn(x1),
      PD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      PE: (x0,x1) => x0.getModifierState(x1),
      PF: (x0,x1) => x0.error(x1),
      PG: (x0,x1) => { x0.value = x1 },
      PH: () => Date.now(),
      PI: a => a.pop(),
      PJ: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      PK: (x0,x1) => { x0.download = x1 },
      PL: (x0,x1,x2,x3,x4,x5,x6,x7,x8,x9) => x0.drawImage(x1,x2,x3,x4,x5,x6,x7,x8,x9),
      PM: x0 => x0.collapseKey,
      PN: x0 => x0.displayName,
      Q: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      QB: o => o.buffer,
      QC: x0 => x0.console,
      QD: (s) => +s,
      QE: x0 => x0.buttons,
      QF: () => globalThis.console,
      QG: (x0,x1) => { x0.value = x1 },
      QH: () => 1000 * performance.now(),
      QI: x0 => new WeakRef(x0),
      QJ: (x0,x1,x2,x3) => x0.removeEventListener(x1,x2,x3),
      QK: (x0,x1) => { x0.href = x1 },
      QL: (x0,x1) => x0.getContext(x1),
      QM: x0 => x0.data,
      QN: x0 => globalThis.firebase_auth.multiFactor(x0),
      R: (x0,x1) => ({initializeEngine: x0,autoStart: x1}),
      RB: Function.prototype.call.bind(DataView.prototype.getUint8),
      RC: () => globalThis.window,
      RD: s => {
        if (!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(s)) {
          return NaN;
        }
        return parseFloat(s);
      },
      RE: x0 => x0.ctrlKey,
      RF: s => s.trimRight(),
      RG: x0 => x0.value,
      RH: x0 => new Uint8Array(x0),
      RI: x0 => x0.deref(),
      RJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      RK: (x0,x1) => x0.createElement(x1),
      RL: (x0,x1) => { x0.height = x1 },
      RM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      RN: x0 => x0.call(),
      S: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      SB: (b, o) => new DataView(b, o),
      SC: (o, c) => o instanceof c,
      SD: s => s.trim(),
      SE: x0 => x0.getBoundingClientRect(),
      SF: x0 => x0.blur(),
      SG: x0 => x0.selectionDirection,
      SH: (x0,x1,x2) => x0.slice(x1,x2),
      SI: () => globalThis.WeakRef,
      SJ: x0 => x0.withCredentials,
      SK: () => globalThis.document,
      SL: (x0,x1) => { x0.width = x1 },
      SM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      SN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      T: x0 => new Promise(x0),
      TB: (b, o, l) => new DataView(b, o, l),
      TC: (string, token) => string.split(token),
      TD: x0 => x0.classList,
      TE: x0 => x0.y,
      TF: x0 => x0.button,
      TG: x0 => x0.selectionStart,
      TH: (x0,x1) => x0.decode(x1),
      TI: (o, offsetInBytes, lengthInBytes) => {
        var dst = new ArrayBuffer(lengthInBytes);
        new Uint8Array(dst).set(new Uint8Array(o, offsetInBytes, lengthInBytes));
        return new DataView(dst);
      },
      TJ: (x0,x1) => { x0.timeout = x1 },
      TK: (x0,x1) => x0.append(x1),
      TL: (x0,x1) => x0.transferFromImageBitmap(x1),
      TM: (x0,x1) => ({next: x0,error: x1}),
      TN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      U: (x0,x1,x2) => x0.call(x1,x2),
      UB: Function.prototype.call.bind(DataView.prototype.getFloat64),
      UC: o => o instanceof Array,
      UD: x0 => x0.relatedTarget,
      UE: x0 => x0.x,
      UF: (x0,x1) => x0.prepend(x1),
      UG: x0 => x0.selectionEnd,
      UH: (x0,x1) => x0.adoptText(x1),
      UI: (a, s, e) => a.slice(s, e),
      UJ: (x0,x1,x2) => x0.setRequestHeader(x1,x2),
      UK: (x0,x1,x2) => x0.insertRule(x1,x2),
      UL: x0 => x0.rasterEndMilliseconds,
      UM: (x0,x1) => globalThis.firebase_messaging.onMessage(x0,x1),
      UN: (x0,x1,x2) => x0.onIdTokenChanged(x1,x2),
      V: (constructor, args) => {
        const factoryFunction = constructor.bind.apply(
            constructor, [null, ...args]);
        return new factoryFunction();
      },
      VB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float64Array) return 1;
        return 2;
      },
      VC: (a, i) => a[i],
      VD: x0 => x0.hasFocus(),
      VE: x0 => x0.top,
      VF: x0 => x0.parentElement,
      VG: x0 => x0.value,
      VH: x0 => x0.first(),
      VI: (x0,x1,x2) => x0.transaction(x1,x2),
      VJ: (x0,x1) => { x0.withCredentials = x1 },
      VK: (x0,x1) => x0.add(x1),
      VL: x0 => x0.rasterStartMilliseconds,
      VM: x0 => globalThis.firebase_messaging.getMessaging(x0),
      VN: x0 => x0.toJSON(),
      W: x0 => new Array(x0),
      WB: Function.prototype.call.bind(DataView.prototype.setFloat64),
      WC: a => a.length,
      WD: x0 => x0.shiftKey,
      WE: x0 => x0.left,
      WF: x0 => x0.innerHeight,
      WG: x0 => x0.selectionDirection,
      WH: x0 => x0.next(),
      WI: (x0,x1) => x0.objectStore(x1),
      WJ: (x0,x1) => { x0.responseType = x1 },
      WK: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      WL: x0 => x0.imageBitmaps,
      WM: x0 => globalThis.firebase_core.getApp(x0),
      WN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      X: o => [o],
      XB: (t, s) => t.set(s),
      XC: (x0,x1) => x0.test(x1),
      XD: x0 => x0.body,
      XE: x0 => x0.scrollTop,
      XF: x0 => x0.innerWidth,
      XG: x0 => x0.selectionStart,
      XH: x0 => x0.current(),
      XI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      XJ: x0 => x0.naturalHeight,
      XK: (x0,x1,x2) => x0.addEventListener(x1,x2),
      XL: x0 => x0.canvasKitMaximumSurfaces,
      XM: x0 => x0.name,
      XN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      Y: (o0, o1) => [o0, o1],
      YB: Function.prototype.call.bind(DataView.prototype.setFloat32),
      YC: x0 => x0.userAgent,
      YD: x0 => x0.visibilityState,
      YE: x0 => x0.offsetTop,
      YF: x0 => x0.height,
      YG: x0 => x0.selectionEnd,
      YH: (x0,x1) => new Intl.v8BreakIterator(x0,x1),
      YI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      YJ: x0 => x0.naturalWidth,
      YK: x0 => x0.preventDefault(),
      YL: x0 => x0.nextSibling,
      YM: (x0,x1,x2) => globalThis.firebase_core.registerVersion(x0,x1,x2),
      YN: (x0,x1,x2) => x0.onAuthStateChanged(x1,x2),
      Z: (o0, o1, o2) => [o0, o1, o2],
      ZB: Function.prototype.call.bind(DataView.prototype.getFloat32),
      ZC: x0 => x0.navigator,
      ZD: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      ZE: x0 => x0.scrollLeft,
      ZF: x0 => x0.width,
      ZG: (x0,x1) => { x0.name = x1 },
      ZH: x0 => x0.v8BreakIterator,
      ZI: (x0,x1) => { x0.onerror = x1 },
      ZJ: (x0,x1) => x0.createElement(x1),
      ZK: x0 => x0.createRange(),
      ZL: (x0,x1) => x0.debug(x1),
      ZM: x0 => globalThis.firebase_auth.OAuthProvider.credentialFromError(x0),
      ZN: x0 => x0.user,
      a: (o0, o1, o2, o3) => [o0, o1, o2, o3],
      aB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float32Array) return 1;
        return 2;
      },
      aC: Function.prototype.call.bind(String.prototype.toLowerCase),
      aD: (a, l) => a.length = l,
      aE: x0 => x0.offsetLeft,
      aF: x0 => x0.clientHeight,
      aG: (x0,x1) => { x0.placeholder = x1 },
      aH: () => globalThis.Intl,
      aI: x0 => x0.close(),
      aJ: (x0,x1) => { x0.pointerEvents = x1 },
      aK: (x0,x1) => x0.selectNode(x1),
      aL: x0 => x0.hostElement,
      aM: x0 => x0.session,
      aN: x0 => globalThis.firebase_auth.OAuthProvider.credentialFromResult(x0),
      b: (x0,x1,x2) => { x0[x1] = x2 },
      bB: Function.prototype.call.bind(DataView.prototype.getUint32),
      bC: Object.is,
      bD: x0 => x0.disconnect(),
      bE: x0 => x0.offsetParent,
      bF: x0 => x0.clientWidth,
      bG: (x0,x1) => { x0.autocomplete = x1 },
      bH: (x0,x1) => x0.segment(x1),
      bI: x0 => x0.message,
      bJ: (x0,x1) => { x0.height = x1 },
      bK: x0 => x0.getSelection(),
      bL: x0 => x0.location,
      bM: x0 => x0.phoneNumber,
      bN: x0 => x0.username,
      c: o => o,
      cB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint32Array) return 1;
        return 2;
      },
      cC: x0 => x0.vendor,
      cD: x0 => new Intl.Locale(x0),
      cE: x0 => x0.offsetY,
      cF: x0 => x0.isConnected,
      cG: (x0,x1) => { x0.type = x1 },
      cH: x0 => x0.index,
      cI: x0 => x0.error,
      cJ: (x0,x1) => { x0.width = x1 },
      cK: x0 => x0.removeAllRanges(),
      cL: (x0,x1) => x0.getModifierState(x1),
      cM: x0 => x0.uid,
      cN: x0 => x0.providerId,
      d: (o, p) => o[p],
      dB: Function.prototype.call.bind(DataView.prototype.getInt32),
      dC: (x0,x1) => x0.createTextNode(x1),
      dD: x0 => x0.region,
      dE: x0 => x0.offsetX,
      dF: x0 => x0.head,
      dG: (x0,x1) => { x0.name = x1 },
      dH: x0 => x0.next(),
      dI: (x0,x1) => { x0.oncomplete = x1 },
      dJ: x0 => x0.style,
      dK: (x0,x1) => x0.addRange(x1),
      dL: x0 => x0.metaKey,
      dM: x0 => x0.enrollmentTime,
      dN: x0 => x0.profile,
      e: () => globalThis,
      eB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int32Array) return 1;
        return 2;
      },
      eC: (x0,x1) => { x0.id = x1 },
      eD: x0 => x0.script,
      eE: (o, p, r) => o.replace(p, () => r),
      eF: (x0,x1) => { x0.content = x1 },
      eG: (x0,x1) => { x0.placeholder = x1 },
      eH: x0 => x0.value,
      eI: x0 => x0.result,
      eJ: (x0,x1) => { x0.src = x1 },
      eK: () => globalThis.window,
      eL: x0 => x0.altKey,
      eM: x0 => x0.factorId,
      eN: x0 => x0.isNewUser,
      f: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      fB: o => o instanceof Uint16Array,
      fC: (x0,x1) => { x0.nonce = x1 },
      fD: x0 => x0.language,
      fE: (x0,x1) => { x0.lastIndex = x1 },
      fF: (x0,x1) => { x0.name = x1 },
      fG: (x0,x1) => { x0.scrollTop = x1 },
      fH: x0 => x0.done,
      fI: (x0,x1,x2) => x0.open(x1,x2),
      fJ: () => globalThis.document,
      fK: (x0,x1) => { x0.innerText = x1 },
      fL: x0 => x0.ctrlKey,
      fM: x0 => x0.displayName,
      fN: x0 => globalThis.firebase_auth.getAdditionalUserInfo(x0),
      g: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gB: Function.prototype.call.bind(DataView.prototype.getUint16),
      gC: x0 => x0.nonce,
      gD: x0 => x0.languages,
      gE: (s, m) => {
        try {
          return new RegExp(s, m);
        } catch (e) {
          return String(e);
        }
      },
      gF: (x0,x1) => x0.removeChild(x1),
      gG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      gH: (o, m, a) => o[m].apply(o, a),
      gI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gJ: x0 => x0.src,
      gK: x0 => x0.offsetY,
      gL: x0 => x0.isComposing,
      gM: x0 => x0.hints,
      gN: (x0,x1,x2) => globalThis.firebase_auth.signInWithEmailAndPassword(x0,x1,x2),
      h: (x0,x1) => ({addView: x0,removeView: x1}),
      hB: o => o instanceof Int16Array,
      hC: () => globalThis.window.flutterConfiguration,
      hD: (x0,x1) => x0.observe(x1),
      hE: o => o instanceof RegExp,
      hF: x0 => x0.firstChild,
      hG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      hH: x0 => x0.iterator,
      hI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      hJ: x0 => x0.close(),
      hK: x0 => x0.offsetX,
      hL: x0 => x0.code,
      hM: x0 => x0.tenantId,
      hN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      i: (l, r) => l === r,
      iB: Function.prototype.call.bind(DataView.prototype.getInt16),
      iC: (x0,x1) => x0.attachShadow(x1),
      iD: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      iE: x0 => x0.dotAll,
      iF: x0 => x0.viewConstraints,
      iG: s => {
        if (/[[\]{}()*+?.\\^$|]/.test(s)) {
            s = s.replace(/[[\]{}()*+?.\\^$|]/g, '\\$&');
        }
        return s;
      },
      iH: () => globalThis.Symbol,
      iI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      iJ: x0 => x0.height,
      iK: x0 => x0.button,
      iL: x0 => x0.repeat,
      iM: x0 => x0.phoneNumber,
      iN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      j: x0 => x0.random(),
      jB: o => o instanceof Uint8ClampedArray,
      jC: (x0,x1) => x0.createElement(x1),
      jD: x0 => new ResizeObserver(x0),
      jE: x0 => x0.unicode,
      jF: x0 => x0.hostElement,
      jG: x0 => x0.keyCode,
      jH: (x0,x1) => new Intl.Segmenter(x0,x1),
      jI: (x0,x1) => { x0.onerror = x1 },
      jJ: x0 => x0.width,
      jK: x0 => x0.classList,
      jL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      jM: x0 => x0.email,
      jN: x0 => x0.port,
      k: o => o,
      kB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint8Array) return 1;
        return 2;
      },
      kC: x0 => x0.scale,
      kD: (x0,x1) => x0.getPropertyValue(x1),
      kE: x0 => x0.ignoreCase,
      kF: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      kG: (x0,x1) => x0.scrollIntoView(x1),
      kH: x0 => x0.Segmenter,
      kI: x0 => x0.error,
      kJ: (x0,x1,x2,x3,x4,x5) => x0.createImageBitmap(x1,x2,x3,x4,x5),
      kK: x0 => x0.sheet,
      kL: x0 => x0.userAgent,
      kM: (x0,x1) => globalThis.firebase_auth.getMultiFactorResolver(x0,x1),
      kN: x0 => x0.host,
      l: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'number') return 1;
        return 2;
      },
      lB: Function.prototype.call.bind(DataView.prototype.setInt32),
      lC: x0 => x0.visualViewport,
      lD: x0 => globalThis.parseFloat(x0),
      lE: x0 => x0.multiline,
      lF: x0 => ({runApp: x0}),
      lG: x0 => x0.multiViewEnabled,
      lH: x0 => x0.buffer,
      lI: (x0,x1) => { x0.onsuccess = x1 },
      lJ: (x0,x1) => x0.createImageBitmap(x1),
      lK: x0 => x0.head,
      lL: x0 => x0.navigator,
      lM: x0 => x0.customData,
      lN: x0 => x0.protocol,
      m: () => globalThis.Math,
      mB: Function.prototype.call.bind(DataView.prototype.setUint32),
      mC: x0 => x0.devicePixelRatio,
      mD: (x0,x1) => x0.getComputedStyle(x1),
      mE: (o, p, r) => o.replaceAll(p, () => r),
      mF: Function.prototype.call.bind(DataView.prototype.getBigInt64),
      mG: (x0,x1) => x0.replaceWith(x1),
      mH: x0 => x0.wasmMemory,
      mI: (x0,x1) => { x0.onupgradeneeded = x1 },
      mJ: x0 => new Blob(x0),
      mK: x0 => x0.clearMarks(),
      mL: (x0,x1,x2) => x0.setItem(x1,x2),
      mM: x0 => x0.message,
      mN: x0 => x0.emulatorConfig,
      n: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      nB: Function.prototype.call.bind(DataView.prototype.setInt16),
      nC: x0 => x0.height,
      nD: x0 => x0.documentElement,
      nE: x0 => x0.deltaMode,
      nF: Function.prototype.call.bind(DataView.prototype.setBigInt64),
      nG: (x0,x1) => { x0.className = x1 },
      nH: () => globalThis.window._flutter_skwasmInstance,
      nI: (x0,x1) => x0.createObjectStore(x1),
      nJ: x0 => x0.close(),
      nK: x0 => x0.clearMeasures(),
      nL: x0 => x0.localStorage,
      nM: x0 => x0.code,
      nN: (x0,x1) => globalThis.firebase_auth.connectAuthEmulator(x0,x1),
      o: b => !!b,
      oB: Function.prototype.call.bind(DataView.prototype.setUint16),
      oC: x0 => x0.width,
      oD: x0 => x0.computedStyleMap(),
      oE: x0 => x0.deltaY,
      oF: (o, start, length) => new BigInt64Array(o.buffer, o.byteOffset + start, length),
      oG: (x0,x1) => { x0.tabIndex = x1 },
      oH: () => new TextDecoder(),
      oI: x0 => x0.indexedDB,
      oJ: x0 => x0.naturalHeight,
      oK: (x0,x1) => x0.parse(x1),
      oL: (x0,x1) => x0.removeItem(x1),
      oM: x0 => x0.idToken,
      oN: x0 => x0.hostname,
      p: () => globalThis.document,
      pB: Function.prototype.call.bind(DataView.prototype.setUint8),
      pC: x0 => x0.screen,
      pD: (x0,x1) => x0.get(x1),
      pE: x0 => x0.deltaX,
      pF: (x0,x1,x2,x3) => x0.pushState(x1,x2,x3),
      pG: (x0,x1) => { x0.action = x1 },
      pH: (map, o, v) => map.set(o, v),
      pI: () => globalThis.window,
      pJ: x0 => x0.naturalWidth,
      pK: (x0,x1,x2) => x0.mark(x1,x2),
      pL: (x0,x1) => x0.getItem(x1),
      pM: x0 => x0.secret,
      pN: x0 => x0.location,
      q: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      qB: Function.prototype.call.bind(DataView.prototype.setInt8),
      qC: (string, times) => string.repeat(times),
      qD: (o, p) => p in o,
      qE: x0 => x0.wheelDeltaY,
      qF: x0 => x0.history,
      qG: (x0,x1) => { x0.method = x1 },
      qH: (map, o) => map.get(o),
      qI: (x0,x1) => x0.delete(x1),
      qJ: (x0,x1) => { x0.src = x1 },
      qK: (x0,x1,x2,x3) => x0.measure(x1,x2,x3),
      qL: (x0,x1) => x0.key(x1),
      qM: x0 => x0.accessToken,
      qN: x0 => x0.measurementId,
      r: (x0,x1) => x0.focus(x1),
      rB: Function.prototype.call.bind(DataView.prototype.getInt8),
      rC: o => {
        if (o === null || o === undefined) return 0;
        if (typeof(o) === 'string') return 1;
        return 2;
      },
      rD: (x0,x1) => { x0.textContent = x1 },
      rE: x0 => x0.wheelDeltaX,
      rF: x0 => x0.search,
      rG: (x0,x1) => { x0.noValidate = x1 },
      rH: () => new WeakMap(),
      rI: x0 => x0.isSecureContext,
      rJ: x0 => x0.displayHeight,
      rK: (o) => {
        const typeofValue = typeof o;
        return (typeofValue === 'object') ||
            typeofValue === 'function';
      },
      rL: x0 => x0.length,
      rM: x0 => x0.signInMethod,
      rN: x0 => x0.appId,
      s: () => ({}),
      sB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int8Array) return 1;
        return 2;
      },
      sC: x0 => x0.tabIndex,
      sD: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      sE: x0 => x0.bottom,
      sF: x0 => x0.location,
      sG: x0 => x0.click(),
      sH: x0 => x0.debugSkipFontRetryDelay,
      sI: x0 => x0.privateKey,
      sJ: x0 => x0.displayWidth,
      sK: () => globalThis.JSON,
      sL: (x0,x1) => x0.querySelector(x1),
      sM: x0 => x0.providerId,
      sN: x0 => x0.messagingSenderId,
      t: (o, p, v) => o[p] = v,
      tB: (o, start, length) => new Float64Array(o.buffer, o.byteOffset + start, length),
      tC: (x0,x1) => x0.contains(x1),
      tD: x0 => x0.matches,
      tE: x0 => x0.right,
      tF: x0 => x0.pathname,
      tG: (x0,x1) => x0.getElementsByClassName(x1),
      tH: (x0,x1,x2) => x0.set(x1,x2),
      tI: x0 => x0.alg,
      tJ: x0 => x0.duration,
      tK: x0 => x0.clearMarks,
      tL: (x0,x1) => x0.append(x1),
      tM: x0 => x0.name,
      tN: x0 => x0.storageBucket,
      u: () => [],
      uB: (o, start, length) => new Float32Array(o.buffer, o.byteOffset + start, length),
      uC: x0 => x0.activeElement,
      uD: (x0,x1) => x0.matchMedia(x1),
      uE: x0 => x0.clientY,
      uF: (x0,x1,x2,x3) => x0.replaceState(x1,x2,x3),
      uG: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      uH: x0 => x0.fontFallbackBaseUrl,
      uI: x0 => x0.userid,
      uJ: (x0,x1) => ({frameIndex: x0,completeFramesOnly: x1}),
      uK: x0 => x0.clearMeasures,
      uL: x0 => x0.body,
      uM: x0 => x0.signOut(),
      uN: x0 => x0.databaseURL,
      v: (a, i) => a.push(i),
      vB: (o, start, length) => new Uint32Array(o.buffer, o.byteOffset + start, length),
      vC: x0 => x0.parentNode,
      vD: x0 => x0.matches,
      vE: x0 => x0.clientX,
      vF: o => {
        const proto = Object.getPrototypeOf(o);
        return proto === Object.prototype || proto === null;
      },
      vG: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF64ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      vH: (handle) => clearInterval(handle),
      vI: x0 => x0.keyid,
      vJ: (x0,x1) => x0.decode(x1),
      vK: x0 => x0.mark,
      vL: (x0,x1) => { x0.id = x1 },
      vM: (x0,x1,x2) => ({errorMap: x0,persistence: x1,popupRedirectResolver: x2}),
      vN: x0 => x0.authDomain,
      w: x0 => new Int8Array(x0),
      wB: (o, start, length) => new Int32Array(o.buffer, o.byteOffset + start, length),
      wC: x0 => x0.tagName,
      wD: o => typeof o === 'function' && o[jsWrappedDartFunctionSymbol] === true,
      wE: x0 => x0.changedTouches,
      wF: o => Object.keys(o),
      wG: (x0,x1) => x0.dispatchEvent(x1),
      wH: (ms, c) =>
      setInterval(() => dartInstance.exports.$invokeCallback(c), ms),
      wI: (x0,x1) => x0.get(x1),
      wJ: x0 => x0.image,
      wK: x0 => x0.measure,
      wL: (x0,x1) => x0.getRandomValues(x1),
      wM: (x0,x1) => globalThis.firebase_auth.initializeAuth(x0,x1),
      wN: x0 => x0.projectId,
      x: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI8ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      xB: (o, start, length) => new Uint16Array(o.buffer, o.byteOffset + start, length),
      xC: x0 => x0.target,
      xD: f => f.dartFunction,
      xE: x0 => x0.key,
      xF: x0 => x0.state,
      xG: (x0,x1) => x0.createEvent(x1),
      xH: () => Date.now(),
      xI: (x0,x1,x2,x3) => x0.sign(x1,x2,x3),
      xJ: x0 => x0.close(),
      xK: () => globalThis.performance,
      xL: (x0,x1,x2,x3) => x0.encrypt(x1,x2,x3),
      xM: () => globalThis.firebase_auth.browserPopupRedirectResolver,
      xN: x0 => x0.apiKey,
      y: x0 => new Uint8Array(x0),
      yB: (o, start, length) => new Int16Array(o.buffer, o.byteOffset + start, length),
      yC: x0 => x0.clientY,
      yD: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      yE: x0 => x0.identifier,
      yF: x0 => x0.hash,
      yG: (x0,x1,x2,x3) => x0.initEvent(x1,x2,x3),
      yH: (a, i) => a.splice(i, 1)[0],
      yI: x0 => x0.subtle,
      yJ: (x0,x1,x2,x3,x4) => ({type: x0,data: x1,premultiplyAlpha: x2,colorSpaceConversion: x3,preferAnimation: x4}),
      yK: x0 => x0.decode(),
      yL: x0 => x0.sessionStorage,
      yM: () => globalThis.firebase_auth.debugErrorMap,
      yN: x0 => x0.options,
      z: x0 => new Uint8ClampedArray(x0),
      zB: (o, start, length) => new Uint8ClampedArray(o.buffer, o.byteOffset + start, length),
      zC: x0 => x0.clientX,
      zD: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      zE: x0 => x0.touches,
      zF: x0 => x0.state,
      zG: x0 => x0.readText(),
      zH: (x0,x1,x2) => x0.insertBefore(x1,x2),
      zI: x0 => x0.crypto,
      zJ: x0 => new window.ImageDecoder(x0),
      zK: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      zL: (x0,x1,x2,x3,x4,x5,x6,x7) => x0.unwrapKey(x1,x2,x3,x4,x5,x6,x7),
      zM: () => globalThis.firebase_auth.browserSessionPersistence,
      zN: () => globalThis.firebase_core.getApps(),

    };

    const baseImports = {
      _: dart2wasm,
      Math: Math,
      Date: Date,
      Object: Object,
      Array: Array,
      Reflect: Reflect,
      WebAssembly: {
        JSTag: WebAssembly.JSTag,
      },
      "": new Proxy({}, { get(_, prop) { return prop; } }),

    };

    

    dartInstance = await WebAssembly.instantiate(this.module, {
      ...baseImports,
      ...additionalImports,
      
    });

    return new InstantiatedApp(this, dartInstance);
  }
}

class InstantiatedApp {
  constructor(compiledApp, instantiatedModule) {
    this.compiledApp = compiledApp;
    this.instantiatedModule = instantiatedModule;
  }

  // Call the main function with the given arguments.
  invokeMain(...args) {
    this.instantiatedModule.exports.$invokeMain(args);
  }
}
