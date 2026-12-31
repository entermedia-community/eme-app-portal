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
      AD: o => {
        if (o === null || o === undefined) return 0;
        if (typeof(o) === 'string') return 1;
        return 2;
      },
      AE: (x0,x1) => { x0.textContent = x1 },
      AF: x0 => x0.identifier,
      AG: (x0,x1) => x0.go(x1),
      AH: x0 => x0.clipboard,
      AI: x0 => x0.id,
      AJ: () => {
        return typeof process != "undefined" &&
               Object.prototype.toString.call(process) == "[object process]" &&
               process.platform == "win32"
      },
      AK: x0 => x0.naturalWidth,
      AL: x0 => x0.classList,
      AM: (x0,x1) => x0.getContext(x1),
      AN: x0 => x0.body,
      AO: x0 => x0.creationTime,
      AP: x0 => x0.read(),
      B: s => printToConsole(s),
      BB: x0 => new Uint16Array(x0),
      BC: (o, start, length) => new Int8Array(o.buffer, o.byteOffset + start, length),
      BD: x0 => x0.tabIndex,
      BE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      BF: x0 => x0.touches,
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
      BK: (x0,x1) => x0.createElement(x1),
      BL: x0 => x0.sheet,
      BM: (x0,x1) => { x0.height = x1 },
      BN: x0 => x0.title,
      BO: x0 => x0.metadata,
      BP: x0 => x0.body,
      C: Function.prototype.call.bind(Number.prototype.toString),
      CB: x0 => new Int32Array(x0),
      CC: (x0,x1) => x0.querySelector(x1),
      CD: (x0,x1) => x0.contains(x1),
      CE: x0 => x0.matches,
      CF: x0 => x0.pressure,
      CG: (x0,x1) => x0.requestAnimationFrame(x1),
      CH: x0 => x0.unlock(),
      CI: x0 => x0.offsetWidth,
      CJ: () => new XMLHttpRequest(),
      CK: (x0,x1) => { x0.pointerEvents = x1 },
      CL: x0 => x0.head,
      CM: (x0,x1) => { x0.width = x1 },
      CN: x0 => x0.fcmOptions,
      CO: x0 => x0.isAnonymous,
      CP: (x0,x1) => new OffscreenCanvas(x0,x1),
      D: Function.prototype.call.bind(BigInt.prototype.toString),
      DB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      DC: (x0,x1) => x0.item(x1),
      DD: x0 => x0.activeElement,
      DE: (x0,x1) => x0.matchMedia(x1),
      DF: x0 => x0.tiltY,
      DG: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      DH: (x0,x1) => x0.lock(x1),
      DI: x0 => x0.stopPropagation(),
      DJ: (x0,x1,x2) => x0.open(x1,x2),
      DK: (x0,x1) => { x0.height = x1 },
      DL: x0 => x0.clearMarks(),
      DM: (x0,x1) => x0.transferFromImageBitmap(x1),
      DN: x0 => x0.notification,
      DO: x0 => x0.emailVerified,
      DP: x0 => x0.assetBase,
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
      ED: x0 => x0.parentNode,
      EE: x0 => x0.matches,
      EF: x0 => x0.tiltX,
      EG: x0 => x0.now(),
      EH: x0 => x0.orientation,
      EI: x0 => x0.disabled,
      EJ: (x0,x1) => x0.send(x1),
      EK: (x0,x1) => { x0.width = x1 },
      EL: x0 => x0.clearMeasures(),
      EM: x0 => x0.rasterEndMilliseconds,
      EN: x0 => x0.messageId,
      EO: x0 => x0.email,
      EP: x0 => x0.loader,
      F: () => new Error().stack,
      FB: x0 => new Float32Array(x0),
      FC: (x0,x1) => x0.querySelectorAll(x1),
      FD: x0 => x0.tagName,
      FE: o => typeof o === 'function' && o[jsWrappedDartFunctionSymbol] === true,
      FF: x0 => x0.pointerType,
      FG: x0 => x0.performance,
      FH: (x0,x1) => x0.querySelector(x1),
      FI: (x0,x1) => { x0.min = x1 },
      FJ: x0 => x0.send(),
      FK: x0 => x0.style,
      FL: (x0,x1) => x0.parse(x1),
      FM: x0 => x0.rasterStartMilliseconds,
      FN: x0 => x0.from,
      FO: x0 => x0.displayName,
      FP: () => globalThis._flutter,
      G: s => JSON.stringify(s),
      GB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF32ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      GC: (x0,x1) => x0.getAttribute(x1),
      GD: x0 => x0.target,
      GE: f => f.dartFunction,
      GF: x0 => x0.pointerId,
      GG: (d, digits) => d.toFixed(digits),
      GH: (x0,x1) => { x0.title = x1 },
      GI: (x0,x1) => { x0.max = x1 },
      GJ: x0 => x0.abort(),
      GK: (x0,x1) => { x0.src = x1 },
      GL: (x0,x1,x2) => x0.mark(x1,x2),
      GM: x0 => x0.imageBitmaps,
      GN: x0 => x0.collapseKey,
      GO: x0 => globalThis.firebase_auth.multiFactor(x0),
      H: Function.prototype.call.bind(Number.prototype.toString),
      HB: x0 => new Float64Array(x0),
      HC: x0 => x0.remove(),
      HD: x0 => x0.clientY,
      HE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      HF: x0 => x0.getCoalescedEvents(),
      HG: x0 => x0.maxHeight,
      HH: (x0,x1) => x0.vibrate(x1),
      HI: (x0,x1) => { x0.disabled = x1 },
      HJ: x0 => x0.upload,
      HK: () => globalThis.document,
      HL: (x0,x1,x2,x3) => x0.measure(x1,x2,x3),
      HM: x0 => x0.canvasKitMaximumSurfaces,
      HN: x0 => x0.data,
      HO: x0 => x0.call(),
      I: Function.prototype.call.bind(String.prototype.indexOf),
      IB: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmF64ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      IC: (x0,x1) => x0.appendChild(x1),
      ID: x0 => x0.clientX,
      IE: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      IF: s => s.trimLeft(),
      IG: x0 => x0.maxWidth,
      IH: x0 => x0.arrayBuffer(),
      II: (x0,x1) => { x0.scrollLeft = x1 },
      IJ: x0 => x0.readyState,
      IK: x0 => x0.src,
      IL: (o) => {
        const typeofValue = typeof o;
        return (typeofValue === 'object') ||
            typeofValue === 'function';
      },
      IM: x0 => x0.nextSibling,
      IN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      IO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      J: (s, p, i) => s.lastIndexOf(p, i),
      JB: x0 => new ArrayBuffer(x0),
      JC: (x0,x1) => x0.append(x1),
      JD: (x0,x1,x2) => x0.addEventListener(x1,x2),
      JE: (p, s, f) => p.then(s, (e) => f(e, e === undefined)),
      JF: s => s.toUpperCase(),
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
      JK: x0 => x0.close(),
      JL: () => globalThis.JSON,
      JM: (x0,x1) => x0.debug(x1),
      JN: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      JO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      K: (exn) => {
        if (exn instanceof Error) {
          return exn.stack;
        } else {
          return null;
        }
      },
      KB: (x0,x1,x2) => new Uint8Array(x0,x1,x2),
      KC: (x0,x1,x2,x3) => x0.setProperty(x1,x2,x3),
      KD: (x0,x1,x2) => x0.setAttribute(x1,x2),
      KE: (o, i) => o[i],
      KF: (x0,x1) => x0[x1],
      KG: x0 => x0.minWidth,
      KH: x0 => x0.status,
      KI: (x0,x1) => { x0.disabled = x1 },
      KJ: x0 => x0.statusText,
      KK: x0 => x0.height,
      KL: x0 => x0.clearMarks,
      KM: x0 => x0.hostElement,
      KN: (x0,x1) => ({next: x0,error: x1}),
      KO: (x0,x1,x2) => x0.onIdTokenChanged(x1,x2),
      L: o => o === undefined,
      LB: (x0,x1,x2) => new DataView(x0,x1,x2),
      LC: x0 => x0.style,
      LD: (x0,x1) => x0.closest(x1),
      LE: o => o.length,
      LF: x0 => x0.index,
      LG: (x0,x1) => x0.removeProperty(x1),
      LH: (x0,x1) => x0.fetch(x1),
      LI: (x0,x1) => x0.getRandomValues(x1),
      LJ: x0 => x0.getAllResponseHeaders(),
      LK: x0 => x0.width,
      LL: x0 => x0.clearMeasures,
      LM: x0 => x0.location,
      LN: (x0,x1) => globalThis.firebase_messaging.onMessage(x0,x1),
      LO: x0 => x0.toJSON(),
      M: o => String(o),
      MB: (o, p) => o[p],
      MC: x0 => x0.debugShowSemanticsNodes,
      MD: (ms, c) =>
      setTimeout(() => dartInstance.exports.$invokeCallback(c),ms),
      ME: o => {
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
      MF: x0 => x0.pop(),
      MG: (x0,x1) => x0.add(x1),
      MH: x0 => x0.content,
      MI: () => globalThis.crypto,
      MJ: x0 => x0.status,
      MK: (x0,x1,x2,x3,x4,x5) => x0.createImageBitmap(x1,x2,x3,x4,x5),
      ML: x0 => x0.mark,
      MM: (x0,x1) => x0.getModifierState(x1),
      MN: x0 => globalThis.firebase_messaging.getMessaging(x0),
      MO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      N: (c) =>
      queueMicrotask(() => dartInstance.exports.$invokeCallback(c)),
      NB: (o) => new DataView(o.buffer, o.byteOffset, o.byteLength),
      NC: o => o,
      ND: (handle) => clearTimeout(handle),
      NE: x0 => x0.language,
      NF: x0 => x0.flags,
      NG: x0 => x0.data,
      NH: x0 => x0.document,
      NI: l => new DataView(new ArrayBuffer(l)),
      NJ: x0 => x0.response,
      NK: (x0,x1) => x0.createImageBitmap(x1),
      NL: x0 => x0.measure,
      NM: x0 => x0.metaKey,
      NN: x0 => globalThis.firebase_core.getApp(x0),
      NO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      O: (x0,x1) => x0.didCreateEngineInitializer(x1),
      OB: Function.prototype.call.bind(Object.getOwnPropertyDescriptor(DataView.prototype, 'byteLength').get),
      OC: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'boolean') return 1;
        return 2;
      },
      OD: x0 => x0.maxTouchPoints,
      OE: (x0,x1,x2,x3) => x0.register(x1,x2,x3),
      OF: (a, s) => a.join(s),
      OG: (x0,x1) => x0.removeAttribute(x1),
      OH: () => typeof dartUseDateNowForTicks !== "undefined",
      OI: (a, i) => a.splice(i, 1),
      OJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      OK: x0 => new Blob(x0),
      OL: () => globalThis.performance,
      OM: x0 => x0.altKey,
      ON: (x0,x1,x2) => globalThis.firebase_core.registerVersion(x0,x1,x2),
      OO: (x0,x1,x2) => x0.onAuthStateChanged(x1,x2),
      P: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      PB: o => o.byteOffset,
      PC: (x0,x1) => x0.warn(x1),
      PD: x0 => x0.platform,
      PE: () => globalThis.window.FinalizationRegistry,
      PF: (x0,x1) => x0.error(x1),
      PG: (x0,x1) => { x0.value = x1 },
      PH: () => Date.now(),
      PI: a => a.pop(),
      PJ: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      PK: x0 => x0.close(),
      PL: x0 => x0.decode(),
      PM: x0 => x0.ctrlKey,
      PN: x0 => globalThis.firebase_auth.OAuthProvider.credentialFromError(x0),
      PO: x0 => x0.user,
      Q: (wasmFunction,f) => finalizeWrapper(f, function() { return wasmFunction(f,arguments.length) }),
      QB: o => o.buffer,
      QC: x0 => x0.console,
      QD: s => new Date(s * 1000).getTimezoneOffset() * 60,
      QE: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      QF: () => globalThis.console,
      QG: (x0,x1) => { x0.value = x1 },
      QH: () => 1000 * performance.now(),
      QI: x0 => new WeakRef(x0),
      QJ: (x0,x1,x2,x3) => x0.removeEventListener(x1,x2,x3),
      QK: x0 => x0.naturalHeight,
      QL: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      QM: x0 => x0.isComposing,
      QN: x0 => x0.session,
      QO: x0 => globalThis.firebase_auth.OAuthProvider.credentialFromResult(x0),
      R: (x0,x1) => ({initializeEngine: x0,autoStart: x1}),
      RB: Function.prototype.call.bind(DataView.prototype.getUint8),
      RC: () => globalThis.window,
      RD: Date.now,
      RE: x0 => new window.FinalizationRegistry(x0),
      RF: s => s.trimRight(),
      RG: x0 => x0.value,
      RH: x0 => new Uint8Array(x0),
      RI: x0 => x0.deref(),
      RJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      RK: x0 => x0.naturalWidth,
      RL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      RM: x0 => x0.code,
      RN: x0 => x0.phoneNumber,
      RO: x0 => x0.username,
      S: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      SB: (b, o) => new DataView(b, o),
      SC: (o, c) => o instanceof c,
      SD: (x0,x1) => x0.contains(x1),
      SE: (x0,x1) => x0.unregister(x1),
      SF: x0 => x0.blur(),
      SG: x0 => x0.selectionDirection,
      SH: (x0,x1,x2) => x0.slice(x1,x2),
      SI: () => globalThis.WeakRef,
      SJ: x0 => x0.withCredentials,
      SK: (x0,x1) => { x0.src = x1 },
      SL: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      SM: x0 => x0.repeat,
      SN: x0 => x0.uid,
      SO: x0 => x0.providerId,
      T: x0 => new Promise(x0),
      TB: (b, o, l) => new DataView(b, o, l),
      TC: (x0,x1) => x0.exec(x1),
      TD: (decoder, codeUnits) => decoder.decode(codeUnits),
      TE: x0 => x0.preventDefault(),
      TF: x0 => x0.button,
      TG: x0 => x0.selectionStart,
      TH: (x0,x1) => x0.decode(x1),
      TI: (o, offsetInBytes, lengthInBytes) => {
        var dst = new ArrayBuffer(lengthInBytes);
        new Uint8Array(dst).set(new Uint8Array(o, offsetInBytes, lengthInBytes));
        return new DataView(dst);
      },
      TJ: (x0,x1) => { x0.timeout = x1 },
      TK: x0 => x0.displayHeight,
      TL: x0 => x0.send(),
      TM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      TN: x0 => x0.enrollmentTime,
      TO: x0 => x0.profile,
      U: (x0,x1,x2) => x0.call(x1,x2),
      UB: Function.prototype.call.bind(DataView.prototype.getFloat64),
      UC: x0 => x0.length,
      UD: () => new TextDecoder("utf-8", {fatal: true}),
      UE: x0 => x0.parent,
      UF: (x0,x1) => x0.prepend(x1),
      UG: x0 => x0.selectionEnd,
      UH: (x0,x1) => x0.adoptText(x1),
      UI: (a, s, e) => a.slice(s, e),
      UJ: (x0,x1,x2) => x0.setRequestHeader(x1,x2),
      UK: x0 => x0.displayWidth,
      UL: x0 => x0.status,
      UM: x0 => x0.userAgent,
      UN: x0 => x0.factorId,
      UO: x0 => x0.isNewUser,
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
      VC: (x0,x1) => { x0.lastIndex = x1 },
      VD: () => new TextDecoder("utf-8", {fatal: false}),
      VE: x0 => x0.timeStamp,
      VF: x0 => x0.parentElement,
      VG: x0 => x0.value,
      VH: x0 => x0.first(),
      VI: (x0,x1,x2) => x0.transaction(x1,x2),
      VJ: (x0,x1) => { x0.withCredentials = x1 },
      VK: x0 => x0.duration,
      VL: x0 => x0.response,
      VM: (x0,x1,x2) => x0.setItem(x1,x2),
      VN: x0 => x0.displayName,
      VO: x0 => globalThis.firebase_auth.getAdditionalUserInfo(x0),
      W: x0 => new Array(x0),
      WB: Function.prototype.call.bind(DataView.prototype.setFloat64),
      WC: (s, m) => {
        try {
          return new RegExp(s, m);
        } catch (e) {
          return String(e);
        }
      },
      WD: (a, i, v) => a[i] = v,
      WE: (x0,x1) => x0.hasAttribute(x1),
      WF: x0 => x0.innerHeight,
      WG: x0 => x0.selectionDirection,
      WH: x0 => x0.next(),
      WI: (x0,x1) => x0.objectStore(x1),
      WJ: (x0,x1) => { x0.responseType = x1 },
      WK: (x0,x1) => ({frameIndex: x0,completeFramesOnly: x1}),
      WL: (x0,x1,x2) => x0.setRequestHeader(x1,x2),
      WM: x0 => x0.localStorage,
      WN: x0 => x0.hints,
      WO: (x0,x1,x2) => globalThis.firebase_auth.signInWithEmailAndPassword(x0,x1,x2),
      X: o => [o],
      XB: (t, s) => t.set(s),
      XC: o => o instanceof RegExp,
      XD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI8ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      XE: x0 => x0.type,
      XF: x0 => x0.innerWidth,
      XG: x0 => x0.selectionStart,
      XH: x0 => x0.current(),
      XI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      XJ: x0 => x0.arrayBuffer(),
      XK: (x0,x1) => x0.decode(x1),
      XL: (x0,x1) => { x0.responseType = x1 },
      XM: (x0,x1) => x0.removeItem(x1),
      XN: x0 => x0.tenantId,
      XO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      Y: (o0, o1) => [o0, o1],
      YB: Function.prototype.call.bind(DataView.prototype.setFloat32),
      YC: (string, times) => string.repeat(times),
      YD: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmI32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      YE: (x0,x1) => x0.getModifierState(x1),
      YF: x0 => x0.height,
      YG: x0 => x0.selectionEnd,
      YH: (x0,x1) => new Intl.v8BreakIterator(x0,x1),
      YI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      YJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      YK: x0 => x0.image,
      YL: () => new XMLHttpRequest(),
      YM: (x0,x1) => x0.getItem(x1),
      YN: x0 => x0.phoneNumber,
      YO: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      Z: (o0, o1, o2) => [o0, o1, o2],
      ZB: Function.prototype.call.bind(DataView.prototype.getFloat32),
      ZC: x0 => x0.dotAll,
      ZD: (s) => +s,
      ZE: x0 => x0.buttons,
      ZF: x0 => x0.width,
      ZG: (x0,x1) => { x0.name = x1 },
      ZH: x0 => x0.v8BreakIterator,
      ZI: (x0,x1) => { x0.onerror = x1 },
      ZJ: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      ZK: x0 => x0.close(),
      ZL: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      ZM: (x0,x1) => x0.key(x1),
      ZN: x0 => x0.email,
      ZO: x0 => x0.port,
      a: (o0, o1, o2, o3) => [o0, o1, o2, o3],
      aB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Float32Array) return 1;
        return 2;
      },
      aC: x0 => x0.unicode,
      aD: s => {
        if (!/^\s*[+-]?(?:Infinity|NaN|(?:\.\d+|\d+(?:\.\d*)?)(?:[eE][+-]?\d+)?)\s*$/.test(s)) {
          return NaN;
        }
        return parseFloat(s);
      },
      aE: x0 => x0.ctrlKey,
      aF: x0 => x0.clientHeight,
      aG: (x0,x1) => { x0.placeholder = x1 },
      aH: () => globalThis.Intl,
      aI: x0 => x0.close(),
      aJ: (x0,x1) => x0.append(x1),
      aK: (x0,x1,x2,x3,x4) => ({type: x0,data: x1,premultiplyAlpha: x2,colorSpaceConversion: x3,preferAnimation: x4}),
      aL: () => new FileReader(),
      aM: x0 => x0.length,
      aN: (x0,x1) => globalThis.firebase_auth.getMultiFactorResolver(x0,x1),
      aO: x0 => x0.host,
      b: (x0,x1,x2) => { x0[x1] = x2 },
      bB: Function.prototype.call.bind(DataView.prototype.getUint32),
      bC: x0 => x0.ignoreCase,
      bD: s => s.trim(),
      bE: x0 => x0.getBoundingClientRect(),
      bF: x0 => x0.clientWidth,
      bG: (x0,x1) => { x0.autocomplete = x1 },
      bH: (x0,x1) => x0.segment(x1),
      bI: x0 => x0.message,
      bJ: x0 => x0.click(),
      bK: x0 => new window.ImageDecoder(x0),
      bL: (x0,x1) => x0.readAsArrayBuffer(x1),
      bM: (x0,x1) => x0.querySelector(x1),
      bN: x0 => x0.customData,
      bO: x0 => x0.protocol,
      c: o => o,
      cB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint32Array) return 1;
        return 2;
      },
      cC: x0 => x0.multiline,
      cD: x0 => x0.classList,
      cE: x0 => x0.y,
      cF: x0 => x0.isConnected,
      cG: (x0,x1) => { x0.type = x1 },
      cH: x0 => x0.index,
      cI: x0 => x0.error,
      cJ: x0 => x0.body,
      cK: x0 => x0.name,
      cL: x0 => x0.result,
      cM: (x0,x1) => { x0.id = x1 },
      cN: x0 => x0.message,
      cO: x0 => x0.emulatorConfig,
      d: (o, p) => o[p],
      dB: Function.prototype.call.bind(DataView.prototype.getInt32),
      dC: (string, token) => string.split(token),
      dD: x0 => x0.relatedTarget,
      dE: x0 => x0.x,
      dF: x0 => x0.head,
      dG: (x0,x1) => { x0.name = x1 },
      dH: x0 => x0.next(),
      dI: (x0,x1) => { x0.oncomplete = x1 },
      dJ: () => globalThis.document,
      dK: x0 => x0.repetitionCount,
      dL: (x0,x1,x2,x3) => x0.open(x1,x2,x3),
      dM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      dN: x0 => x0.code,
      dO: (x0,x1) => globalThis.firebase_auth.connectAuthEmulator(x0,x1),
      e: () => globalThis,
      eB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int32Array) return 1;
        return 2;
      },
      eC: o => o instanceof Array,
      eD: x0 => x0.hasFocus(),
      eE: x0 => x0.top,
      eF: (x0,x1) => { x0.content = x1 },
      eG: (x0,x1) => { x0.placeholder = x1 },
      eH: x0 => x0.value,
      eI: x0 => x0.result,
      eJ: (x0,x1) => { x0.oncancel = x1 },
      eK: x0 => x0.frameCount,
      eL: x0 => x0.type,
      eM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      eN: x0 => x0.idToken,
      eO: x0 => x0.hostname,
      f: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      fB: o => o instanceof Uint16Array,
      fC: (a, i) => a[i],
      fD: x0 => x0.shiftKey,
      fE: x0 => x0.left,
      fF: (x0,x1) => { x0.name = x1 },
      fG: (x0,x1) => { x0.scrollTop = x1 },
      fH: x0 => x0.done,
      fI: (x0,x1,x2) => x0.open(x1,x2),
      fJ: (x0,x1) => x0.item(x1),
      fK: x0 => x0.selectedTrack,
      fL: x0 => x0.vendor,
      fM: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      fN: x0 => x0.secret,
      fO: x0 => x0.location,
      g: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gB: Function.prototype.call.bind(DataView.prototype.getUint16),
      gC: a => a.length,
      gD: x0 => x0.body,
      gE: x0 => x0.scrollTop,
      gF: (x0,x1) => x0.removeChild(x1),
      gG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      gH: (o, m, a) => o[m].apply(o, a),
      gI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      gJ: x0 => x0.remove(),
      gK: x0 => x0.completed,
      gL: x0 => x0.navigator,
      gM: (x0,x1) => { x0.onerror = x1 },
      gN: x0 => x0.accessToken,
      gO: x0 => x0.name,
      h: (x0,x1) => ({addView: x0,removeView: x1}),
      hB: o => o instanceof Int16Array,
      hC: (x0,x1) => x0.test(x1),
      hD: x0 => x0.visibilityState,
      hE: x0 => x0.offsetTop,
      hF: x0 => x0.firstChild,
      hG: (x0,x1,x2) => x0.setSelectionRange(x1,x2),
      hH: x0 => x0.iterator,
      hI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      hJ: x0 => x0.size,
      hK: x0 => x0.ready,
      hL: x0 => x0.protocol,
      hM: x0 => x0.type,
      hN: x0 => x0.signInMethod,
      hO: x0 => x0.measurementId,
      i: (l, r) => l === r,
      iB: Function.prototype.call.bind(DataView.prototype.getInt16),
      iC: x0 => x0.userAgent,
      iD: (x0,x1,x2) => x0.removeEventListener(x1,x2),
      iE: x0 => x0.scrollLeft,
      iF: x0 => x0.viewConstraints,
      iG: s => {
        if (/[[\]{}()*+?.\\^$|]/.test(s)) {
            s = s.replace(/[[\]{}()*+?.\\^$|]/g, '\\$&');
        }
        return s;
      },
      iH: () => globalThis.Symbol,
      iI: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      iJ: x0 => x0.name,
      iK: x0 => x0.tracks,
      iL: (x0,x1,x2) => x0.close(x1,x2),
      iM: x0 => x0.lastModified,
      iN: x0 => x0.providerId,
      iO: x0 => x0.appId,
      j: x0 => x0.random(),
      jB: o => o instanceof Uint8ClampedArray,
      jC: x0 => x0.navigator,
      jD: (a, l) => a.length = l,
      jE: x0 => x0.offsetLeft,
      jF: x0 => x0.hostElement,
      jG: x0 => x0.keyCode,
      jH: (x0,x1) => new Intl.Segmenter(x0,x1),
      jI: (x0,x1) => { x0.onerror = x1 },
      jJ: x0 => x0.length,
      jK: () => globalThis.window.ImageDecoder,
      jL: x0 => x0.close(),
      jM: x0 => x0.target,
      jN: x0 => x0.name,
      jO: x0 => x0.messagingSenderId,
      k: o => o,
      kB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Uint8Array) return 1;
        return 2;
      },
      kC: Function.prototype.call.bind(String.prototype.toLowerCase),
      kD: x0 => x0.disconnect(),
      kE: x0 => x0.offsetParent,
      kF: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      kG: (x0,x1) => x0.scrollIntoView(x1),
      kH: x0 => x0.Segmenter,
      kI: x0 => x0.error,
      kJ: x0 => x0.files,
      kK: (x0,x1) => x0.append(x1),
      kL: (x0,x1) => x0.send(x1),
      kM: (x0,x1) => x0.replaceChildren(x1),
      kN: x0 => x0.signOut(),
      kO: x0 => x0.storageBucket,
      l: o => {
        if (o === undefined || o === null) return 0;
        if (typeof o === 'number') return 1;
        return 2;
      },
      lB: Function.prototype.call.bind(DataView.prototype.setInt32),
      lC: Object.is,
      lD: x0 => new Intl.Locale(x0),
      lE: x0 => x0.offsetY,
      lF: x0 => ({runApp: x0}),
      lG: x0 => x0.multiViewEnabled,
      lH: x0 => x0.buffer,
      lI: (x0,x1) => { x0.onsuccess = x1 },
      lJ: (x0,x1) => { x0.onchange = x1 },
      lK: (x0,x1,x2) => x0.insertRule(x1,x2),
      lL: () => new Array(),
      lM: (x0,x1,x2) => x0.setAttribute(x1,x2),
      lN: (x0,x1,x2) => ({errorMap: x0,persistence: x1,popupRedirectResolver: x2}),
      lO: x0 => x0.databaseURL,
      m: () => globalThis.Math,
      mB: Function.prototype.call.bind(DataView.prototype.setUint32),
      mC: x0 => x0.vendor,
      mD: x0 => x0.region,
      mE: x0 => x0.offsetX,
      mF: Function.prototype.call.bind(DataView.prototype.getBigInt64),
      mG: (x0,x1) => x0.replaceWith(x1),
      mH: x0 => x0.wasmMemory,
      mI: (x0,x1) => { x0.onupgradeneeded = x1 },
      mJ: (x0,x1) => { x0.display = x1 },
      mK: (x0,x1) => x0.add(x1),
      mL: (x0,x1) => new WebSocket(x0,x1),
      mM: (x0,x1) => { x0.accept = x1 },
      mN: (x0,x1) => globalThis.firebase_auth.initializeAuth(x0,x1),
      mO: x0 => x0.authDomain,
      n: (x0,x1,x2,x3) => x0.addEventListener(x1,x2,x3),
      nB: Function.prototype.call.bind(DataView.prototype.setInt16),
      nC: (x0,x1) => x0.createTextNode(x1),
      nD: x0 => x0.script,
      nE: (o, p, r) => o.replace(p, () => r),
      nF: Function.prototype.call.bind(DataView.prototype.setBigInt64),
      nG: (x0,x1) => { x0.className = x1 },
      nH: () => globalThis.window._flutter_skwasmInstance,
      nI: (x0,x1) => x0.createObjectStore(x1),
      nJ: x0 => x0.style,
      nK: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      nL: x0 => x0.reason,
      nM: (x0,x1) => x0.getRandomValues(x1),
      nN: () => globalThis.firebase_auth.browserPopupRedirectResolver,
      nO: x0 => x0.projectId,
      o: b => !!b,
      oB: Function.prototype.call.bind(DataView.prototype.setUint16),
      oC: (x0,x1) => { x0.id = x1 },
      oD: x0 => x0.language,
      oE: (o, p, r) => o.replaceAll(p, () => r),
      oF: (o, start, length) => new BigInt64Array(o.buffer, o.byteOffset + start, length),
      oG: (x0,x1) => { x0.tabIndex = x1 },
      oH: () => new TextDecoder(),
      oI: x0 => x0.indexedDB,
      oJ: (x0,x1) => { x0.multiple = x1 },
      oK: (x0,x1,x2) => x0.addEventListener(x1,x2),
      oL: x0 => x0.code,
      oM: (x0,x1,x2,x3) => x0.encrypt(x1,x2,x3),
      oN: () => globalThis.firebase_auth.debugErrorMap,
      oO: x0 => x0.apiKey,
      p: () => globalThis.document,
      pB: Function.prototype.call.bind(DataView.prototype.setUint8),
      pC: (x0,x1) => { x0.nonce = x1 },
      pD: x0 => x0.languages,
      pE: x0 => x0.deltaMode,
      pF: (x0,x1,x2,x3) => x0.pushState(x1,x2,x3),
      pG: (x0,x1) => { x0.action = x1 },
      pH: (map, o, v) => map.set(o, v),
      pI: () => globalThis.window,
      pJ: (x0,x1) => { x0.type = x1 },
      pK: x0 => x0.preventDefault(),
      pL: (o, t) => typeof o === t,
      pM: x0 => x0.sessionStorage,
      pN: () => globalThis.firebase_auth.browserSessionPersistence,
      pO: x0 => x0.options,
      q: (wasmFunction,f) => finalizeWrapper(f, function(x0) { return wasmFunction(f,arguments.length,x0) }),
      qB: Function.prototype.call.bind(DataView.prototype.setInt8),
      qC: x0 => x0.nonce,
      qD: (x0,x1) => x0.observe(x1),
      qE: x0 => x0.deltaY,
      qF: x0 => x0.history,
      qG: (x0,x1) => { x0.method = x1 },
      qH: (map, o) => map.get(o),
      qI: (x0,x1) => x0.delete(x1),
      qJ: (x0,x1) => x0.createElement(x1),
      qK: x0 => x0.createRange(),
      qL: x0 => x0.data,
      qM: (x0,x1,x2,x3,x4,x5,x6,x7) => x0.unwrapKey(x1,x2,x3,x4,x5,x6,x7),
      qN: () => globalThis.firebase_auth.browserLocalPersistence,
      qO: () => globalThis.firebase_core.getApps(),
      r: (x0,x1) => x0.focus(x1),
      rB: Function.prototype.call.bind(DataView.prototype.getInt8),
      rC: () => globalThis.window.flutterConfiguration,
      rD: (wasmFunction,f) => finalizeWrapper(f, function(x0,x1) { return wasmFunction(f,arguments.length,x0,x1) }),
      rE: x0 => x0.deltaX,
      rF: x0 => x0.search,
      rG: (x0,x1) => { x0.noValidate = x1 },
      rH: () => new WeakMap(),
      rI: x0 => x0.isSecureContext,
      rJ: (o, p) => p in o,
      rK: (x0,x1) => x0.selectNode(x1),
      rL: x0 => x0.readyState,
      rM: (x0,x1,x2,x3,x4,x5) => x0.importKey(x1,x2,x3,x4,x5),
      rN: () => globalThis.firebase_auth.indexedDBLocalPersistence,
      rO: x0 => x0.href,
      s: () => ({}),
      sB: o => {
        if (o === null || o === undefined) return 0;
        if (o instanceof Int8Array) return 1;
        return 2;
      },
      sC: (x0,x1) => x0.attachShadow(x1),
      sD: x0 => new ResizeObserver(x0),
      sE: x0 => x0.wheelDeltaY,
      sF: x0 => x0.location,
      sG: x0 => x0.click(),
      sH: x0 => x0.debugSkipFontRetryDelay,
      sI: x0 => x0.privateKey,
      sJ: x0 => x0.groups,
      sK: x0 => x0.getSelection(),
      sL: (x0,x1) => { x0.binaryType = x1 },
      sM: (x0,x1,x2,x3,x4) => x0.wrapKey(x1,x2,x3,x4),
      sN: x0 => x0.providerId,
      sO: x0 => x0.extraAssets,
      t: (o, p, v) => o[p] = v,
      tB: (o, start, length) => new Float64Array(o.buffer, o.byteOffset + start, length),
      tC: (x0,x1) => x0.createElement(x1),
      tD: (x0,x1) => x0.getPropertyValue(x1),
      tE: x0 => x0.wheelDeltaX,
      tF: x0 => x0.pathname,
      tG: (x0,x1) => x0.getElementsByClassName(x1),
      tH: (x0,x1,x2) => x0.set(x1,x2),
      tI: x0 => x0.alg,
      tJ: x0 => ({type: x0}),
      tK: x0 => x0.removeAllRanges(),
      tL: (x0,x1,x2,x3) => ({userid: x0,keyid: x1,alg: x2,privateKey: x3}),
      tM: (x0,x1,x2,x3) => x0.decrypt(x1,x2,x3),
      tN: x0 => x0.uid,
      tO: x0 => x0.fontManifest,
      u: () => [],
      uB: (o, start, length) => new Float32Array(o.buffer, o.byteOffset + start, length),
      uC: x0 => x0.scale,
      uD: x0 => globalThis.parseFloat(x0),
      uE: x0 => x0.bottom,
      uF: (x0,x1,x2,x3) => x0.replaceState(x1,x2,x3),
      uG: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const setValue = dartInstance.exports.$wasmF32ArraySet;
        for (let i = 0; i < length; i++) {
          setValue(wasmArray, wasmArrayOffset + i, jsArray[jsArrayOffset + i]);
        }
      },
      uH: x0 => x0.fontFallbackBaseUrl,
      uI: x0 => x0.userid,
      uJ: (x0,x1) => new Blob(x0,x1),
      uK: (x0,x1) => x0.addRange(x1),
      uL: (x0,x1,x2) => x0.put(x1,x2),
      uM: x0 => x0.message,
      uN: x0 => x0.providerData,
      uO: x0 => x0.assetManifest,
      v: (a, i) => a.push(i),
      vB: (o, start, length) => new Uint32Array(o.buffer, o.byteOffset + start, length),
      vC: x0 => x0.visualViewport,
      vD: (x0,x1) => x0.getComputedStyle(x1),
      vE: x0 => x0.right,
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
      vJ: x0 => globalThis.URL.createObjectURL(x0),
      vK: () => globalThis.window,
      vL: (x0,x1,x2) => x0.exportKey(x1,x2),
      vM: x0 => x0.code,
      vN: x0 => x0.tenantId,
      vO: x0 => x0.buildConfig,
      w: x0 => new Int8Array(x0),
      wB: (o, start, length) => new Int32Array(o.buffer, o.byteOffset + start, length),
      wC: x0 => x0.devicePixelRatio,
      wD: x0 => x0.documentElement,
      wE: x0 => x0.clientY,
      wF: o => Object.keys(o),
      wG: (x0,x1) => x0.dispatchEvent(x1),
      wH: (ms, c) =>
      setInterval(() => dartInstance.exports.$invokeCallback(c), ms),
      wI: (x0,x1) => x0.get(x1),
      wJ: x0 => globalThis.URL.revokeObjectURL(x0),
      wK: (x0,x1) => { x0.innerText = x1 },
      wL: (x0,x1,x2,x3) => x0.generateKey(x1,x2,x3),
      wM: x0 => globalThis.firebase_messaging.unregister(x0),
      wN: x0 => x0.refreshToken,
      wO: x0 => x0.length,
      x: (jsArray, jsArrayOffset, wasmArray, wasmArrayOffset, length) => {
        const getValue = dartInstance.exports.$wasmI8ArrayGet;
        for (let i = 0; i < length; i++) {
          jsArray[jsArrayOffset + i] = getValue(wasmArray, wasmArrayOffset + i);
        }
      },
      xB: (o, start, length) => new Uint16Array(o.buffer, o.byteOffset + start, length),
      xC: x0 => x0.height,
      xD: x0 => x0.computedStyleMap(),
      xE: x0 => x0.clientX,
      xF: x0 => x0.state,
      xG: (x0,x1) => x0.createEvent(x1),
      xH: () => Date.now(),
      xI: (x0,x1,x2,x3) => x0.sign(x1,x2,x3),
      xJ: (x0,x1) => { x0.download = x1 },
      xK: x0 => x0.offsetY,
      xL: x0 => x0.publicKey,
      xM: x0 => x0.link,
      xN: x0 => x0.photoURL,
      xO: x0 => x0.getReader(),
      y: x0 => new Uint8Array(x0),
      yB: (o, start, length) => new Int16Array(o.buffer, o.byteOffset + start, length),
      yC: x0 => x0.width,
      yD: (x0,x1) => x0.get(x1),
      yE: x0 => x0.changedTouches,
      yF: x0 => x0.hash,
      yG: (x0,x1,x2,x3) => x0.initEvent(x1,x2,x3),
      yH: (a, i) => a.splice(i, 1)[0],
      yI: x0 => x0.subtle,
      yJ: (x0,x1) => { x0.href = x1 },
      yK: x0 => x0.offsetX,
      yL: x0 => x0.privateKey,
      yM: x0 => x0.analyticsLabel,
      yN: x0 => x0.phoneNumber,
      yO: x0 => x0.value,
      z: x0 => new Uint8ClampedArray(x0),
      zB: (o, start, length) => new Uint8ClampedArray(o.buffer, o.byteOffset + start, length),
      zC: x0 => x0.screen,
      zD: (o, p) => p in o,
      zE: x0 => x0.key,
      zF: x0 => x0.state,
      zG: x0 => x0.readText(),
      zH: (x0,x1,x2) => x0.insertBefore(x1,x2),
      zI: x0 => x0.crypto,
      zJ: x0 => x0.naturalHeight,
      zK: x0 => x0.button,
      zL: (x0,x1,x2,x3,x4,x5,x6,x7,x8,x9) => x0.drawImage(x1,x2,x3,x4,x5,x6,x7,x8,x9),
      zM: x0 => x0.image,
      zN: x0 => x0.lastSignInTime,
      zO: x0 => x0.done,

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
