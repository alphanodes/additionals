import { vi } from 'vitest';
import { readFileSync } from 'fs';
import { resolve } from 'path';

// Suppress jsdom/Stimulus "Node is not defined" errors during DOM cleanup.
// Stimulus's MutationObserver fires when jsdom tears down the DOM between tests,
// but the global Node constant is already gone at that point.
const originalError = console.error;
console.error = (...args) => {
  if (typeof args[0] === 'string' && args[0].includes('Node is not defined')) { return; }
  originalError.call(console, ...args);
};

if (typeof process !== 'undefined' && process.stderr) {
  const originalWrite = process.stderr.write.bind(process.stderr);
  process.stderr.write = (chunk, ...args) => {
    if (typeof chunk === 'string' && chunk.includes('Node is not defined')) { return true; }
    return originalWrite(chunk, ...args);
  };
}

// A top-level function of a script, taken from its source without running
// it: the scripts register document listeners, which their own tests would
// register a second time when they load them. deps are the functions it calls.
function scriptFunction(file, name, deps = {}) {
  const source = readFileSync(resolve(__dirname, '../../assets/javascripts', file), 'utf-8');
  const body = source.match(new RegExp(`^function ${name}\\([\\s\\S]*?^\\}$`, 'm'))[0];
  return new Function(...Object.keys(deps), `return ${body};`)(...Object.values(deps));
}

// Mock AdditionalsHelpers (normally provided by additionals_stimulus.js), its
// tooltip helpers are the real ones
const tooltipsAvailable = scriptFunction('additionals_stimulus.js', 'tooltipsAvailable');
globalThis.AdditionalsHelpers = {
  csrfToken: () => 'test-csrf-token',
  fetchJSON: vi.fn(),
  tooltipsAvailable,
  titleCutText: scriptFunction('additionals_stimulus.js', 'titleCutText', { tooltipsAvailable }),
};

// escapeHtml of additionals.js, where it is global
globalThis.escapeHtml = scriptFunction('additionals.js', 'escapeHtml');

// Same implementation as Redmine Core's sanitizeHTML (application-legacy.js), which
// escapes &, < and > only - a stricter stand-in would hide missing quote escaping.
globalThis.sanitizeHTML = (str) => {
  const temp = document.createElement('span');
  temp.textContent = str;
  return temp.innerHTML;
};

// Polyfill Element.scrollIntoView (not implemented in jsdom)
if (typeof Element.prototype.scrollIntoView !== 'function') {
  Element.prototype.scrollIntoView = function () {};
}
