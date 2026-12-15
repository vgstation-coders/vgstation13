// Code smell audit (yarn tgui:sonar): SonarJS's recommended rules, nothing else.

import sonarjs from 'eslint-plugin-sonarjs';

import { ignores, languageOptions } from './eslint.config.mjs';

export default [
  ignores,
  {
    files: ['**/*.{js,cjs,mjs,jsx,ts,tsx}'],
    languageOptions,
  },
  sonarjs.configs.recommended,
];
