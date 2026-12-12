import { describe, it, expect } from 'vitest';
import { readFileSync } from 'fs';
import { resolve } from 'path';

// TODO(Redmine 7.0 EOL): remove with the options of the date picker
describe('additionals.js with Redmine 7.0', () => {
  it('defines the options of the date picker for pages without calendar headers', () => {
    // the date picker of Redmine 7.0 (application-legacy.js)
    window.jQuery = { fn: { datepickerFallback() {} } };
    const globalEval = eval; // eslint-disable-line no-eval
    globalEval(readFileSync(resolve(__dirname, '../../assets/javascripts/additionals.js'), 'utf-8'));

    expect(window.datepickerOptions).toEqual({});
  });
});
