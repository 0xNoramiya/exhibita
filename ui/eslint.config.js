import js from '@eslint/js'
import globals from 'globals'

export default [
  { ignores: ['dist/', 'screenshots/'] },
  js.configs.recommended,
  { languageOptions: { globals: globals.browser } },
  { files: ['tools/*.mjs'], languageOptions: { globals: globals.node } },
]
