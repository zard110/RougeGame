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
      window.screens = [];
      window.stages = [];
      window.fufeng.state = (...args) => {
        [window.screenName] = args;
        window.hud = args[5] && JSON.parse(args[5]);
        if (window.screens.at(-1) !== args[0]) window.screens.push(args[0]);
        if (window.hud?.stage != null && window.stages.at(-1) !== window.hud.stage) {
          window.stages.push(window.hud.stage);
        }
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
  const order = [0, 1, 4, 2, 3, 5];
  const moves = ['attack', 'dash', 'potion', 'dart', 'skill', 'interact'];
  async function step(stage, phase, action) {
    await page.waitForFunction(([stage, phase, action]) => {
      const h = window.hud;
      return h?.stage === stage && h.phase === phase && h.academy === action &&
        h.ready && !h[action];
    }, [stage, phase, action], {timeout: 15000});
    assert.equal(await page.evaluate(() => window.hud.lesson), order[stage]);
    const guided = page.locator('#pad .guided');
    assert.equal(await guided.count(), touch ? 1 : 0);
    if (touch) {
      assert.equal(await guided.getAttribute('data-action'), action);
      assert(await guided.isVisible());
      assert.equal(await page.locator('#pad .held').count(), 0);
      const visible = await page.locator('#pad button:visible').evaluateAll(nodes =>
        nodes.map(button => button.dataset.action).sort());
      const expected = stage === 5 ? [] : moves.slice(0,stage);
      if (action !== 'move') expected.push(action);
      assert.deepEqual(visible, expected.sort());
      assert.equal(await page.locator('#pad button:visible:not([aria-disabled=true])').count(), action === 'move' ? 0 : 1);
    } else assert(await page.locator('#pad').isHidden());
    console.log(name, stage + 1, action);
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
  async function transition(stage) {
    // If a slow renderer has already crossed the boundary, assert the next
    // state as usual rather than forcing the engine to wait for a screenshot.
    await page.waitForFunction(stage => window.hud?.complete || window.hud?.stage > stage ||
      window.screenName === 'story', stage, {timeout: 15000});
    if (await page.evaluate(() => window.hud?.complete)) {
      await page.screenshot({path: path.join(output, name + '-feedback-' + (stage+1) + '.png')});
      if (stage < 5) {
        assert.equal(await page.locator('#pad .held').count(), 0);
        await page.waitForFunction(stage => window.hud?.stage === stage + 1, stage, {timeout: 15000});
      }
    }
  }
  const slots = () => page.evaluate(() => [0, 1].map(i => localStorage.getItem('fufeng.journey.' + i)));
  try {
    await load();
    await shot('start');
    if (touch) await menu(185, 280, 'play');
    else {
      await page.keyboard.press('Enter');
      await wait('play');
    }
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
    await page.evaluate(() => { window.screens = [window.screenName]; });
    await shot('move');
    await hold('move', 'd', () => window.hud?.academy === 'attack');
    await step(0, 1, 'attack');
    await shot('attack');
    await hold('attack', 'x', () => window.hud?.complete || window.hud?.stage === 1);
    await transition(0);

    await step(1, 0, 'dash');
    await shot('warning');
    // The first warning may finish while a slow browser captures it.
    for (let attempt = 0; attempt < 3; attempt++) {
      await page.waitForFunction(() => window.hud?.complete || window.hud?.stage === 2 ||
        (window.hud?.ready && !window.hud.dash));
      if (await page.evaluate(() => window.hud?.complete || window.hud?.stage === 2)) break;
      await use('dash', 'Space');
      await page.waitForFunction(() => window.hud?.dash || window.hud?.complete || window.hud?.stage === 2);
    }
    await transition(1);
    await step(2, 0, 'potion');
    const checkpoint = await context.storageState();
    await shot('potion');
    await use('potion', 'q');
    await transition(2);
    await step(3, 0, 'dart');
    await shot('throw');
    if (touch) await use('dart', 'k');
    else await page.mouse.click(760, 460, {button: 'right'});
    await step(3, 1, 'dart');
    if (touch) assert.equal(await page.locator('[data-action=dart] span').textContent(), '收镖');
    await shot('recall');
    await use('dart', 'k');
    await transition(3);
    for (let i = 0; i < 3; i++) {
      await step(4, i, 'skill');
      await shot('skill-' + i);
      await use('skill', 'l');
      if (i < 2) {
        await page.waitForFunction(i => !window.hud?.ready || window.hud?.phase !== i, i);
        await shot('skill-hit-' + i);
      }
    }
    await transition(4);
    await step(5, 0, 'move');
    if (touch) await page.setViewportSize({width: 568, height: 320});
    await shot('flag');
    await hold('move', 'd', () => window.hud?.academy === 'interact');
    await step(5, 1, 'interact');
    await shot('confirm');
    await use('interact', 'e');
    await transition(5);
    await wait('story');
    assert.deepEqual(await page.evaluate(() => window.screens), ['play', 'story']);
    assert.deepEqual(await page.evaluate(() => window.stages), [0,1,2,3,4,5]);
    await shot('story');
    if (touch) await page.setViewportSize(viewport);
    await menu(1040, 615, 'play');
    assert.equal(await page.locator('#pad .guided, #pad [aria-disabled=true]').count(), 0);
    if (touch) assert.equal(await page.locator('#pad button:visible').count(), 5);
    await shot('campaign');
    await pause();
    await menu(340, 515, 'title');
    const saved = await slots();
    await shot('return');
    await menu(194, 390, 'play'); // review without disturbing the real run
    await step(0, 0, 'move');
    assert(await page.evaluate(() => window.hud.reviewing));
    await pause();
    await menu(340, 365, 'title');
    assert.deepEqual(await slots(), saved);
    await menu(183, 338, 'styles'); // second journey still offers a choice of styles
    await menu(645, 569, 'title');
    await menu(188, 280, 'play');
    await pause();

    // Open the actual mid-story checkpoint under another disposable browser profile.
    const resumed = await browser.newContext({viewport, hasTouch: touch, isMobile: touch, storageState: checkpoint});
    try {
      const tab = await resumed.newPage();
      tab.on('pageerror', err => errors.push(err.message));
      tab.on('console', msg => { if (msg.type() === 'error') errors.push(msg.text()); });
      await tab.goto(url);
      await tab.locator('#tools').waitFor({timeout: 90000});
      await tab.screenshot({path: path.join(output, name + '-resume-title.png')});
      await tab.evaluate(() => {
        const original = window.fufeng.state;
        window.fufeng.state = (...args) => {
          window.hud = args[5] && JSON.parse(args[5]);
          original(...args);
        };
      });
      const rect = await tab.locator('#canvas').boundingBox();
      const point = [rect.x + rect.width * 185/1280, rect.y + rect.height * 280/720];
      if (touch) await tab.touchscreen.tap(...point);
      else await tab.keyboard.press('Enter');
      await tab.waitForFunction(() => window.hud?.stage === 2 && window.hud?.academy === 'potion' && !window.hud.reviewing);
      await tab.screenshot({path: path.join(output, name + '-resumed.png')});
    } finally {
      await resumed.close();
    }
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
