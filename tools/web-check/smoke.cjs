// node tools/web-check/smoke.cjs http://127.0.0.1:8080/ work/web-smoke
// Requires Playwright in Node's search path. Uses disposable browser profiles.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');

const [url, output] = process.argv.slice(2);
assert(url && output, 'Provide a game URL and a fresh report directory.');
fs.mkdirSync(output, { recursive: true });

// Read only known scalar fields of a recent Godot 4 save. No game debug hooks.
function inspectSlot(encoded, slot) {
  const bytes = Buffer.from(encoded, 'base64');
  assert.equal(bytes.toString('ascii', 0, 4), 'FFX1');
  assert.equal(bytes.readUInt32LE(4), bytes.length - 12);
  function field(key, type) {
    const length = Buffer.alloc(4);
    length.writeUInt32LE(key.length);
    const offset = bytes.indexOf(Buffer.concat([length, Buffer.from(key)]));
    assert(offset > 0, 'Missing ' + key);
    const value = offset + 4 + Math.ceil(key.length / 4) * 4;
    assert.equal(bytes.readUInt32LE(value), type, key);
    return value + 4;
  }
  const number = key => bytes.readUInt32LE(field(key, 2));
  const revision = number('revision');
  assert.equal(revision % 2, slot);
  const pos = field('pos', 5);
  return {
    revision, room: number('room'), id: number('id'), tick: number('tick'),
    slashes: number('slashes'), x: bytes.readFloatLE(pos), y: bytes.readFloatLE(pos + 4),
    lowFx: Boolean(bytes.readUInt32LE(field('low_fx', 1))),
  };
}

// Monitor actual samples on a parallel branch without routing or playing audio.
function monitorAudio() {
  const meters = [];
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (target, ...args) {
    const result = connect.call(this, target, ...args);
    if (target === this.context.destination) {
      const meter = this.context.createAnalyser();
      connect.call(this, meter);
      meters.push(meter);
    }
    return result;
  };
  window.signalPeak = () => {
    let peak = 0;
    for (const meter of meters) {
      const data = new Float32Array(meter.fftSize);
      meter.getFloatTimeDomainData(data);
      for (const sample of data) peak = Math.max(peak, Math.abs(sample));
    }
    return peak;
  };
}

async function run(browser, mobile) {
  const name = mobile ? 'touch' : 'desktop';
  const context = await browser.newContext({
    viewport: mobile ? {width: 844, height: 390} : {width: 1280, height: 720},
    hasTouch: mobile, isMobile: mobile,
  });
  await context.addInitScript(monitorAudio);
  const page = await context.newPage();
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => { if (m.type() === 'error') errors.push(m.text()); });
  page.on('request', req => {
    if (/^https?:/.test(req.url()) && new URL(req.url()).origin !== new URL(url).origin) {
      errors.push('Unexpected external request ' + req.url());
    }
  });
  const shot = label => page.screenshot({path: path.join(output, name + '-' + label + '.png')});
  async function load() {
    await page.locator('#tools').waitFor({ timeout: 90000 });
    // Observe the same screen names the game sends the browser controls.
    await page.evaluate(() => {
      const publish = window.fufeng.state;
      window.fufeng.state = (screen, ...rest) => {
        window.gameScreen = screen;
        publish(screen, ...rest);
      };
    });
  }
  const wait = screen => page.waitForFunction(s => window.gameScreen === s, screen, {timeout: 15000});
  const press = selector => mobile ? page.locator(selector).tap() : page.locator(selector).click();
  async function menu(x, y, screen) {
    const box = await page.locator('#canvas').boundingBox();
    await (mobile ? page.touchscreen.tap : page.mouse.click).call(
      mobile ? page.touchscreen : page.mouse, box.x + x * box.width / 1280, box.y + y * box.height / 720
    );
    if (screen) await wait(screen);
  }
  async function records() {
    const raw = await page.evaluate(() => [0, 1].map(i => localStorage.getItem('fufeng.journey.' + i)));
    assert(raw.every(Boolean), 'Both save slots must be present');
    const result = raw.map(inspectSlot).sort((a, b) => b.revision - a.revision);
    assert.equal(result[0].revision, result[1].revision + 1);
    return result;
  }
  async function audioPeak() {
    const peak = await page.waitForFunction(() => {
      const v = window.signalPeak();
      return v > 0.0001 && v;
    }, null, {timeout: 10000});
    return peak.jsonValue();
  }
  try {
    console.log(name, 'loading', url);
    await page.goto(url);
    await load();
    await shot('title');
    await menu(185, 444, 'settings');
    await menu(470, 340); // Low effects
    await menu(490, 545, 'title');
    const initialPeak = await audioPeak();
    await press('#audio');
    await page.waitForFunction(() => document.querySelector('#audio').ariaPressed === 'true');
    await page.waitForTimeout(600);
    await page.waitForFunction(() => window.signalPeak() < 0.00001, null, {timeout: 5000});
    await press('#audio');
    const restoredPeak = await audioPeak();
    await press('#fullscreen');
    await page.waitForFunction(() => Boolean(document.fullscreenElement));
    if (mobile) await press('#fullscreen');
    else await page.keyboard.press('F11');
    await page.waitForFunction(() => !document.fullscreenElement);
    await menu(184, 280, 'play');
    await press('#pause');
    await wait('pause');
    await menu(360, 364, 'story'); // skip the introduction
    await menu(1040, 615, 'play');
    await page.locator('#pause').waitFor();
    assert.equal(await page.locator('#pad [aria-disabled=true], #pad .guided').count(), 0);
    if (mobile) assert.equal(await page.locator('#pad button:visible').count(), 5);
    if (mobile) {
      const driver = await context.newCDPSession(page);
      const point = async (selector, id, ratio) => {
        const r = await page.locator(selector).boundingBox();
        return { id, x: r.x + r.width * ratio, y: r.y + r.height / 2 };
      };
      const finger = await point('#stick', 1, .5);
      const sword = await point('[data-action=attack]', 2, .5);
      const move = await point('#stick', 1, .86);
      const dispatch = (type, ...touchPoints) => driver.send('Input.dispatchTouchEvent', {type, touchPoints});
      await dispatch('touchStart', finger, sword);
      await dispatch('touchMove', move, sword);
      await page.waitForFunction(() => document.querySelectorAll('#pad .held').length === 2);
      await page.waitForTimeout(620);
      await shot('combat');
      await dispatch('touchEnd');
      await press('#pause');
    } else {
      assert(await page.locator('#pad').isHidden());
      await page.keyboard.down('d');
      await page.keyboard.down('j');
      await page.waitForTimeout(620);
      await shot('combat');
      await page.keyboard.up('d');
      await page.keyboard.up('j');
      await page.keyboard.press('Escape');
    }
    await wait('pause');
    await shot('pause');
    const before = await records();
    assert(before[0].lowFx, 'Low effects setting was not saved');
    assert(before[0].x > before[1].x + 10, 'Player did not move right');
    assert(before[0].slashes > 0, 'Attack did not fire');
    await page.reload();
    await load();
    await menu(184, 280, 'play');
    await audioPeak();
    await press('#pause');
    await wait('pause');
    const after = await records();
    assert.equal(after[0].room, before[0].room);
    assert.equal(after[0].id, before[0].id);
    assert(after[0].tick > before[0].tick);
    assert(after[0].lowFx && after[0].slashes >= before[0].slashes);
    assert.deepEqual(errors, []);
    const report = { initialPeak, restoredPeak, before, after };
    fs.writeFileSync(path.join(output, name + '.json'), JSON.stringify(report, null, 2));
    console.log(name, report);
  } catch (error) {
    await shot('failure').catch(() => {});
    console.error(name, errors, await page.evaluate(() => window.gameScreen).catch(() => null));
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
    console.log('WEB_SMOKE_OK');
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });
