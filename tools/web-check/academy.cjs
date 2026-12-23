// node tools/web-check/academy.cjs http://127.0.0.1:8080/ work/web-academy
// Real input only. Observe the HUD sent to the web shell in a disposable profile.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');
const [url, output] = process.argv.slice(2);
assert(url && output, 'Provide a game URL and a fresh report directory.');
fs.mkdirSync(output, { recursive: true });

async function run(browser, touch) {
  const name = touch ? 'touch' : 'desktop';
  const viewport = touch ? {width: 844, height: 390} : {width: 1280, height: 720};
  const context = await browser.newContext({viewport, hasTouch: touch, isMobile: touch});
  const page = await context.newPage();
  const driver = touch && await context.newCDPSession(page);
  const errors = [];
  page.on('pageerror', err => errors.push(err.message));
  page.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()); });
  const wait = screen => page.waitForFunction(s => window.screenName === s, screen, {timeout: 15000});
  const shot = async label => {
    await page.evaluate(() => new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(() => resolve()))));
    await page.screenshot({path: path.join(output, name + '-' + label + '.png')});
  };
  async function load() {
    await page.goto(url);
    await page.locator('#tools').waitFor({timeout: 90000});
    await page.evaluate(() => {
      const publish = window.fufeng.state;
      window.fufeng.state = (...args) => {
        [window.screenName] = args;
        window.hud = args[5] && JSON.parse(args[5]);
        publish(...args);
      };
    });
  }
  async function menu(x, y, expected) {
    const r = await page.locator('#canvas').boundingBox();
    const point = [r.x + r.width * x / 1280, r.y + r.height * y / 720];
    if (touch) await page.touchscreen.tap(...point);
    else await page.mouse.click(...point);
    if (expected) await wait(expected);
  }
  async function step(lesson, phase, action) {
    await page.waitForFunction(([lesson, phase, action]) => {
      const h = window.hud;
      return h?.lesson === lesson && h.phase === phase && h.academy === action && !h[action];
    }, [lesson, phase, action], {timeout: 12000});
    const guided = page.locator('#pad .guided');
    assert.equal(await guided.count(), touch ? 1 : 0);
    if (touch) {
      assert.equal(await guided.getAttribute('data-action'), action);
      assert(await guided.isVisible());
      assert.equal(await page.locator('#pad .held').count(), 0);
    } else assert(await page.locator('#pad').isHidden());
    console.log(name, lesson + 1, phase + 1, action);
  }
  async function hold(action, key, until) {
    if (touch) {
      const r = await page.locator('[data-action=' + action + ']').boundingBox();
      const finger = { id: 1, x: r.x + r.width * .5, y: r.y + r.height * .5 };
      const send = (type, ...touchPoints) => driver.send('Input.dispatchTouchEvent', {type, touchPoints});
      await send('touchStart', finger);
      if (action === 'move') await send('touchMove', {...finger, x: r.x + r.width * .86});
      try { await page.waitForFunction(until, null, {timeout: 8000}); }
      finally { await send('touchEnd'); }
    } else {
      await page.keyboard.down(key);
      try { await page.waitForFunction(until, null, {timeout: 8000}); }
      finally { await page.keyboard.up(key); }
    }
  }
  const use = (action, key) => touch ? page.locator('[data-action=' + action + ']').tap() : page.keyboard.press(key);
  async function pause() {
    if (touch) await page.locator('#pause').tap();
    else await page.keyboard.press('Escape');
    await wait('pause');
    assert(await page.locator('#pad').isHidden());
    assert.equal(await page.locator('.guided').count(), 0);
  }
  async function finish(i) {
    // Capture feedback while it plays. Slow renderers may have reached the
    // next screen already, so the actual assertion is the resulting menu.
    const playing = await page.waitForFunction(() => {
      if (window.screenName === 'graduated') return 'menu';
      if (window.hud?.complete) return 'feedback';
    }, null, {timeout: 15000});
    if (await playing.jsonValue() === 'feedback') {
      await page.screenshot({path: path.join(output, name + '-feedback-' + i + '.png')});
    }
    await wait('graduated');
    assert(await page.locator('#pad').isHidden());
    assert.equal(await page.locator('.guided').count(), 0);
    await shot('done-' + i);
    if (i < 6) await menu(354, 287, 'play');
  }
  try {
    await load();
    if (touch) await menu(185, 280, 'academy');
    else {
      await page.keyboard.press('Enter');
      await wait('academy');
    }
    await shot('academy');
    await menu(260, 268, 'play');
    await step(0, 0, 'move');
    if (touch) {
      await page.setViewportSize({width: 390, height: 844});
      await page.locator('#lesson').waitFor();
      await shot('portrait');
      await page.setViewportSize(viewport);
    }
    await pause();
    await shot('paused');
    if (!touch) {
      await menu(360, 485, 'settings');
      await menu(420, 410, 'bindings');
      await menu(395, 479); // rebind attack
      await page.keyboard.press('x');
      await page.keyboard.press('Escape');
      await wait('settings');
      await page.keyboard.press('Escape');
      await wait('pause');
    }
    await menu(355, 302, 'play'); // restart
    await step(0, 0, 'move');
    await shot('move');
    await hold('move', 'd', () => window.hud?.academy === 'attack');
    await step(0, 1, 'attack');
    await shot('attack');
    await hold('attack', 'x', () => window.hud?.complete || window.screenName === 'graduated');
    await finish(1);
    await step(1, 0, 'dash');
    await shot('warning');
    // A slow browser may already have missed the first warning.
    for (let attempt = 0; attempt < 3; attempt++) {
      await page.waitForFunction(() => window.screenName === 'graduated' || window.hud?.complete ||
        (window.hud?.goal === '闪出红圈' && !window.hud.dash));
      if (await page.evaluate(() => window.screenName === 'graduated' || window.hud?.complete)) break;
      await use('dash', 'Space');
      await page.waitForFunction(() => window.hud?.dash || window.hud?.complete || window.screenName === 'graduated');
    }
    await finish(2);
    await step(2, 0, 'dart');
    if (touch) await use('dart', 'k');
    else await page.mouse.click(760, 460, {button: 'right'});
    await step(2, 1, 'dart');
    if (touch) assert.equal(await page.locator('[data-action=dart] span').textContent(), '收镖');
    await shot('recall');
    await use('dart', 'k');
    await finish(3);
    for (let i = 0; i < 3; i++) {
      await step(3, i, 'skill');
      await shot('skill-' + i);
      await use('skill', 'l');
    }
    await finish(4);
    await step(4, 0, 'potion');
    await shot('potion');
    await use('potion', 'q');
    await finish(5);
    await step(5, 0, 'move');
    await pause();
    await menu(360, 242, 'play');
    await step(5, 0, 'move');
    if (touch) await page.setViewportSize({width: 568, height: 320});
    await shot('fork');
    await hold('move', 'd', () => window.hud?.academy === 'interact');
    await step(5, 1, 'interact');
    await shot('confirm');
    await use('interact', 'e');
    await finish(6);
    if (touch) await page.setViewportSize(viewport);
    await menu(360, 363, 'play'); // repeat from completion
    await step(5, 0, 'move');
    await pause();
    await menu(360, 364, 'academy');
    await shot('complete');
    await load();
    if (!touch) {
      await page.keyboard.press('Enter'); // all six completed, default is now Start
      await wait('styles');
      await page.keyboard.press('Escape');
      await wait('title');
    }
    await menu(185, 280, 'academy');
    await shot('reloaded');
    await menu(651, 437, 'play'); // direct selection
    await step(4, 0, 'potion');
    assert.deepEqual(errors, []);
  } catch (error) {
    await shot('failure').catch(() => {});
    console.error(name, errors, await page.evaluate(() => [window.screenName, window.hud]).catch(() => null));
    throw error;
  } finally {
    await context.close();
  }
}

(async () => {
  const browser = await chromium.launch({
    channel: process.env.WEB_CHECK_CHANNEL || 'chrome',
    args: ['--enable-unsafe-swiftshader'],
  });
  try {
    await run(browser, false);
    await run(browser, true);
    console.log('WEB_ACADEMY_OK');
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
