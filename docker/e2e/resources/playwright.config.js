// Extends the Playwright configuration of the e2e-test-runner image, to give a loaded CI runner more time to display
// the expected elements: 15 seconds instead of the 5 seconds of Playwright.
const config = require('/app/e2e/engines/playwright/playwright.config.js');

module.exports = { ...config, expect: { ...config.expect, timeout: 15000 } };
