import svelte from 'rollup-plugin-svelte';
import resolve from '@rollup/plugin-node-resolve';
import terser from '@rollup/plugin-terser';
import css from 'rollup-plugin-css-only';

const production = !process.env.ROLLUP_WATCH;

export default {
  input: 'src/main.js',
  output: { format: 'iife', name: 'mdw', file: 'public/build/bundle.js' },
  plugins: [
    svelte({ compilerOptions: { dev: !production }, onwarn: (w, h) => !w.code.startsWith('a11y') && h(w) }),
    css({ output: 'bundle.css' }),
    resolve({ browser: true, dedupe: ['svelte'], exportConditions: ['svelte'] }),
    production && !process.env.NOMIN && terser(),
  ],
};
