// Extends the Playwright configuration of the e2e-test-runner image, to give a loaded CI runner more time: 15 seconds
// to display the expected elements, instead of the 5 seconds of Playwright, and 15 seconds for each action and HTTP
// request, instead of the 10 seconds of the image.
const config = require('/app/e2e/engines/playwright/playwright.config.js');

module.exports = {
  ...config,
  use: { ...config.use, actionTimeout: 15000 },
  expect: { ...config.expect, timeout: 15000 },
};
