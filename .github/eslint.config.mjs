import globals from "globals";

export default [{
  files: ["**/*.js"],
  languageOptions: {
    ecmaVersion: 2022,
    sourceType: "script",
    globals: { ...globals.browser, ...globals.serviceworker, supabase: "readonly", Sentry: "readonly", flatpickr: "readonly", XLSX: "readonly" },
  },
  rules: {
    "no-undef": "error",
    "no-dupe-keys": "error",
    "no-redeclare": "error",
    "no-func-assign": "error",
    "no-const-assign": "error",
    "no-dupe-else-if": "error",
    "no-duplicate-case": "error",
    "no-unsafe-optional-chaining": "error",
    "use-isnan": "error",
    "valid-typeof": "error",
  },
}];
