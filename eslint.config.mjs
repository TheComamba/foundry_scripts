// Shared ESLint configuration for Foundry VTT module projects.
//
// setup.sh creates an eslint.config.mjs in the project root that re-exports this config, so
// editors pick it up. Projects can extend it there, e.g.:
//
//   import foundryConfig from "./foundry_scripts/eslint.config.mjs";
//   export default [
//       ...foundryConfig,
//       { languageOptions: { globals: { MyModuleGlobal: "readonly" } } },
//   ];
//
// The packages imported here are devDependencies of the project (installed by setup.sh); they
// resolve from the project's node_modules because this repository is a submodule of it.

import js from "@eslint/js";
import globals from "globals";

// Globals provided by Foundry VTT at runtime. Many of them are deprecated in favour of the
// foundry.* namespace in newer Foundry versions, but they are still widely used.
export const foundryGlobals = Object.fromEntries(
    [
        // Core
        "CONFIG",
        "CONST",
        "foundry",
        "game",
        "Hooks",
        "ui",
        "canvas",
        // v14 globals from client/client.mjs: ForcedDeletion, ForcedReplacement.create, i18n.localize
        "_del",
        "_replace",
        "_loc",
        // Bundled libraries
        "$",
        "jQuery",
        "Handlebars",
        "PIXI",
        // Documents
        "ActiveEffect",
        "Actor",
        "Adventure",
        "AmbientLightDocument",
        "AmbientSoundDocument",
        "Card",
        "Cards",
        "ChatMessage",
        "Combat",
        "Combatant",
        "DrawingDocument",
        "FogExploration",
        "Folder",
        "Item",
        "JournalEntry",
        "JournalEntryPage",
        "Macro",
        "MeasuredTemplateDocument",
        "NoteDocument",
        "Playlist",
        "PlaylistSound",
        "RegionBehavior",
        "RegionDocument",
        "RollTable",
        "Scene",
        "Setting",
        "TableResult",
        "TileDocument",
        "TokenDocument",
        "User",
        "WallDocument",
        // Canvas placeables
        "AmbientLight",
        "AmbientSound",
        "Drawing",
        "MeasuredTemplate",
        "Note",
        "Tile",
        "Token",
        "Wall",
        // Applications
        "ActorSheet",
        "Application",
        "Dialog",
        "DocumentSheet",
        "DocumentSheetConfig",
        "FilePicker",
        "FormApplication",
        "ItemSheet",
        "JournalSheet",
        "SettingsConfig",
        "TextEditor",
        // Utilities
        "Roll",
        "debounce",
        "duplicate",
        "expandObject",
        "flattenObject",
        "fromUuid",
        "fromUuidSync",
        "getProperty",
        "getTemplate",
        "isNewerVersion",
        "loadTemplates",
        "mergeObject",
        "randomID",
        "renderTemplate",
        "setProperty",
    ].map((name) => [name, "readonly"]),
);

export default [
    {
        // ESLint does not read .gitignore; lint.sh only passes files git knows about anyway,
        // this is for running eslint directly (e.g. from an editor).
        ignores: ["foundry_scripts/**", "coverage/**", "dist/**", "venv/**"],
    },
    js.configs.recommended,
    {
        languageOptions: {
            ecmaVersion: "latest",
            sourceType: "module",
            globals: {
                ...globals.browser,
                ...foundryGlobals,
            },
        },
        linterOptions: {
            reportUnusedDisableDirectives: "error",
        },
        rules: {
            eqeqeq: ["error", "always", { null: "ignore" }],
            "no-unused-vars": [
                "error",
                { argsIgnorePattern: "^_", varsIgnorePattern: "^_", caughtErrorsIgnorePattern: "^_" },
            ],
            "no-var": "error",
            "prefer-const": "error",
        },
    },
    {
        files: ["**/*.cjs"],
        languageOptions: { sourceType: "commonjs" },
    },
    {
        // Tests, mocks, tooling and config files run in Node.js.
        files: [
            "test/**",
            "tests/**",
            "__mocks__/**",
            "scripts/**",
            "**/*.test.*",
            "**/*.spec.*",
            "*.config.*",
            "*.setup.*",
        ],
        languageOptions: {
            globals: {
                ...globals.node,
                ...globals.mocha,
            },
        },
    },
];
