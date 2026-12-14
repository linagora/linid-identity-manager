# UI Theming

## 🎯 Purpose

This guide explains how to **customize the look and feel** of LinId Identity Manager using **design tokens, themes, and
CSS overrides**.

LinId uses **Quasar** as the frontend framework. The UI can be themed globally or per namespace.

---

## 🧩 Theming Overview

| Configuration                       | Purpose                                                             |
| ----------------------------------- | ------------------------------------------------------------------- |
| `themeVariables` (in `config.json`) | Define colors used throughout the application                       |
| `designFiles` (in `config.json`)    | List of design JSON files that override Quasar component attributes |
| `theme-style.css` (separate file)   | Apply global CSS overrides (served from the resources folder)       |

---

## 1️⃣ Design Configuration (in `config.json`)

- Specifies a list of **design JSON files** to be loaded from the resources folder
- Each design file defines **component-level defaults** globally or for a **specific namespace / layout**
- Examples of attributes:
  - `dense`, `outline`, `color`, `noCaps`, `align`, `inlineLabel`, etc.

### Example in `config.json`

```json id="designfiles-example"
{
  "designFiles": [
    "design/default.json",
    "design/base-layout.json",
    "design/accounts-page.json",
    "design/organizational-units-page.json"
  ]
}
```

### Example design file (e.g., `design/default.json`)

```json id="design-example"
{
  "default": {
    "q-btn": {
      "dense": true,
      "outline": true,
      "color": "primary",
      "noCaps": true
    },
    "q-tabs": {
      "dense": false,
      "align": "left",
      "noCaps": true,
      "inlineLabel": true,
      "activeBgColor": "primary"
    }
  },
  "base-layout": {
    "header": {
      "q-img": {
        "src": "/toolbarApplicationLogo.svg"
      }
    }
  }
}
```

> ⚠️ Design files must be placed in the `/design` subfolder of your resources directory.
> You can override any Quasar component property globally or in a specific layout/namespace.

---

## 2️⃣ Theme Colors (in `config.json`)

- Defines **primary, secondary, accent, dark, positive, negative, info, warning colors** under the `themeVariables` key
- Used by Quasar components that reference these color names

### Example in `config.json`

```json id="theme-example"
{
  "themeVariables": {
    "primary": "#0A84FF",
    "secondary": "#64748B",
    "accent": "#6E56CF",
    "dark": "#0F1B33",
    "positive": "#12B76A",
    "negative": "#F04438",
    "info": "#0BA5EC",
    "warning": "#F79009",
    "background": "#F3F6FB",
    "background-search-bar": "#EEF3FA"
  }
}
```

The default palette follows the Twake identity: the Twake blue as primary color, on a light blue-grey background.
Besides the Quasar colors, `background` paints the pages and `background-search-bar` the fields. Each entry becomes
the CSS variable `--q-<name>`.

> ⚠️ Colors defined here are referenced in design files via the `color` property.
> The build-time fallbacks of these colors in `ui/src/css/quasar.variables.scss` follow the same palette: keep both in
> sync.

---

## 3️⃣ CSS Overrides (`theme-style.css`)

- Allows **global CSS customizations**
- Can be used for advanced styling not covered by design files
- Typical use cases:
  - Custom fonts
  - Margins/paddings adjustments
  - Custom animations or transitions

The default `theme-style.css` starts with **design tokens**, CSS variables prefixed with `--lid-`, that the rest of
the file uses, and its brand shades derive from the `primary` color of `themeVariables`. Since a deployment replaces
the whole file, copy the default `theme-style.css` and edit the tokens at its top to adapt the theme without rewriting
the rules:

| Token                                                                       | Purpose                                                               |
| --------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| `--lid-header-gradient`                                                     | Background of the header                                              |
| `--lid-header-glass`, `--lid-header-glass-*`                                | Translucent pills of the header (version, profile, tabs)              |
| `--lid-text`, `--lid-text-muted`                                            | Text colors, the main one and the muted one                           |
| `--lid-surface`, `--lid-surface-muted`                                      | Cards, and the header row of the tables                               |
| `--lid-border`, `--lid-border-subtle`, `--lid-border-strong`                | Borders of the cards, of the table rows and lists, and of the fields  |
| `--lid-primary-strong`                                                      | Dark shade of the primary color (active tab, role badges, title bars) |
| `--lid-row-hover`, `--lid-primary-soft`                                     | Tinted backgrounds (hovered rows, badges, outline buttons)            |
| `--lid-radius-sm`, `--lid-radius`, `--lid-radius-lg`, `--lid-radius-pill`   | Corner radii                                                          |
| `--lid-shadow-sm`, `--lid-shadow`, `--lid-shadow-lg`, `--lid-shadow-header` | Elevations                                                            |
| `--lid-focus-ring`                                                          | Focus outline of the fields and buttons                               |
| `--lid-transition`                                                          | Duration and easing of the hover and focus transitions                |

```css
:root {
  --lid-header-gradient: linear-gradient(115deg, #3a0b4d 0%, #7a1fa2 100%);
  --lid-radius: 0.25rem;
}
```

---

## ⚙️ How to Apply Themes

**Update `config.json`** with your theme colors under `themeVariables` and list your design files under
`designFiles`:

> ⚠️ Namespace-specific overrides in design files take precedence over global defaults.

```json
{
  "themeVariables": {
    "primary": "#0A84FF",
    "secondary": "#64748B"
    // ... other colors
  },
  "designFiles": [
    "design/default.json",
    "design/base-layout.json",
    "design/custom.json"
  ]
}
```

---

## 📝 Best Practices

- Keep `themeVariables` in `config.json` **simple and consistent**
- Create separate design JSON files **for different namespaces/pages** (e.g., `design/accounts-page.json`,
  `design/applications-page.json`)
- Use design files for **component behavior adjustments**, not just colors
- Use `theme-style.css` **sparingly** for advanced tweaks
- Test changes in **different layouts and screen sizes**
- Document customizations for future maintenance
- Ensure all design files referenced in `config.json` exist in the `/design` resources folder

---

## ➡️ Next Steps

- Define **claims per application**:
  👉 [authentication/claims](../authentication/claims.md)

- Configure **application settings**:
  👉 [application/config-files](../application/config-files.md)
