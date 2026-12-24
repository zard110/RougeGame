(() => {
  'use strict';

  const byId = id => document.getElementById(id);
  const canvas = byId('canvas');
  const cover = byId('cover');
  const tools = byId('tools');
  const pad = byId('pad');
  const stick = byId('stick');
  const lesson = byId('lesson');
  const fullscreen = byId('fullscreen');
  const buttons = Object.fromEntries(
    Array.from(pad.querySelectorAll('button'), button => [button.dataset.action, button])
  );
  const controls = [stick, ...Object.values(buttons)];
  let lastLesson;
  let failed = false;
  let ready = false;
  let playing = false;
  let touch = matchMedia('(pointer: coarse)').matches;
  let send = null;
  let noticeTimer;
  let loadTimer;

  function notice(text) {
    const toast = byId('notice');
    toast.textContent = text;
    toast.hidden = false;
    clearTimeout(noticeTimer);
    noticeTimer = setTimeout(() => { toast.hidden = true; }, 4200);
  }

  function setToggle(button, active, label) {
    button.setAttribute('aria-pressed', active);
    button.setAttribute('aria-label', label);
    button.title = label;
  }

  function updateHud(hud) {
    const dart = buttons.dart;
    dart.classList.toggle('ready', hud.thrown);
    const label = hud.thrown ? '收镖' : '投镖';
    if (dart.lastElementChild.textContent !== label) dart.lastElementChild.textContent = label;
    buttons.potion.querySelector('b').textContent = hud.flasks;
    for (const action of ['dart', 'skill', 'dash', 'potion']) {
      const button = buttons[action];
      if (hud[action] > 0) button.dataset.cool = hud[action].toFixed(1);
      else delete button.dataset.cool;
    }
  }

  function guide(hud) {
    const training = touch && hud?.lesson != null;
    if (lastLesson !== hud?.lesson || hud?.complete) clearPointers();
    lastLesson = hud?.lesson;
    const active = training && hud.academy;
    for (const control of controls) {
      const action = control.dataset.action;
      const current = action === active && hud.ready;
      control.hidden = training && !hud.learned.includes(action);
      control.classList.toggle('guided', current);
      // Introduced actions keep their normal positions, without accepting a
      // second move during the demonstration or a pointer held across scenes.
      const locked = training && (hud.complete || (action !== 'move' && !current));
      if (locked) control.setAttribute('aria-disabled', 'true');
      else control.removeAttribute('aria-disabled');
    }
    lesson.hidden = !training;
    if (lesson.hidden) return;
    const input = !hud.ready ? '' : active === 'move' ? '左摇杆' :
      (buttons[active].querySelector('span') || buttons[active]).textContent;
    const message = input ? input + ' · ' + hud.goal : hud.goal;
    if (lesson.firstElementChild.textContent !== message) lesson.firstElementChild.textContent = message;
    if (lesson.lastElementChild.textContent !== hud.effect) lesson.lastElementChild.textContent = hud.effect;
  }

  function state(screen, mode, practice, muted, persistent, hud) {
    if (failed) return;
    if (!ready) {
      ready = true;
      clearTimeout(loadTimer);
      // Keep the illustrated cover until Godot has drawn its first menu.
      requestAnimationFrame(() => requestAnimationFrame(() => {
        if (failed) return;
        cover.hidden = true;
        tools.hidden = false;
        canvas.focus();
      }));
    }
    playing = screen === 'play';
    tools.classList.toggle('playing', playing);
    byId('pause').hidden = !playing;
    pad.hidden = !playing || !touch;
    pad.classList.toggle('choice', mode === 'choice');
    // Godot clears held actions on screen changes. Drop stale DOM captures too.
    for (const [id, target] of pointers) {
      if (pad.hidden || (target !== stick && (target === buttons.interact) !== (mode === 'choice'))) {
        release(id, false);
      }
    }
    setToggle(byId('audio'), muted, muted ? '取消静音' : '静音');
    if (persistent) byId('saving').textContent = '';
    else if (!byId('saving').textContent) {
      byId('saving').textContent = '存档仅本次有效';
      notice('浏览器无法保存进度，刷新或关闭网页后进度会丢失。');
    }
    const data = hud && JSON.parse(hud);
    if (data) updateHud(data);
    guide(data);
  }

  // Two alternating slots use the same serialized data as the native game.
  // null means inaccessible storage, distinct from an unused slot.
  window.fufeng = {
    bind(callback) {
      send = callback;
      send('touch', Number(touch), 0);
      if (document.hidden) send('blur', 1, 0);
    },
    state,
    readSlot(index) {
      try { return localStorage.getItem('fufeng.journey.' + index) ?? ''; }
      catch { return null; }
    },
    writeSlot(index, data) {
      try {
        localStorage.setItem('fufeng.journey.' + index, data);
        return true;
      } catch { return false; }
    },
  };

  // Pointer capture keeps each finger assigned to its own control until release.
  const pointers = new Map();
  function move(event) {
    const rect = stick.getBoundingClientRect();
    const dx = event.clientX - rect.left - rect.width / 2;
    const dy = event.clientY - rect.top - rect.height / 2;
    const radius = rect.width * .29;
    const length = Math.max(radius, Math.hypot(dx, dy));
    const x = dx / length;
    const y = dy / length;
    stick.firstElementChild.style.transform = 'translate(' + x * radius + 'px,' + y * radius + 'px)';
    send('move', x, y);
  }
  function release(id, notify = true) {
    const target = pointers.get(id);
    if (!target) return;
    pointers.delete(id);
    target.classList.remove('held');
    if (target === stick) stick.firstElementChild.style.transform = '';
    if (target.hasPointerCapture(id)) target.releasePointerCapture(id);
    if (notify) send(target.dataset.action, 0, 0);
  }
  function clearPointers() {
    for (const id of pointers.keys()) release(id, false);
  }
  pad.addEventListener('pointerdown', event => {
    const target = event.target.closest('[data-action]');
    if (!target || event.button !== 0) return;
    event.preventDefault();
    if (target.classList.contains('held') || target.getAttribute('aria-disabled') === 'true') return;
    target.setPointerCapture(event.pointerId);
    pointers.set(event.pointerId, target);
    target.classList.add('held');
    if (target === stick) move(event);
    else send(target.dataset.action, 1, 0);
  });
  pad.addEventListener('pointermove', event => {
    if (pointers.get(event.pointerId) === stick) move(event);
  });
  for (const type of ['pointerup', 'pointercancel', 'lostpointercapture']) {
    pad.addEventListener(type, event => release(event.pointerId));
  }

  function setTouch(enabled) {
    if (enabled === touch) return;
    clearPointers();
    touch = enabled;
    send?.('touch', Number(touch), 0);
  }
  window.addEventListener('pointerdown', event => {
    if (event.pointerType === 'touch' || event.pointerType === 'pen') setTouch(true);
    else if (event.target === canvas) setTouch(false);
    if (event.target === byId('field')) canvas.focus();
  }, true);
  window.addEventListener('contextmenu', event => event.preventDefault());
  tools.addEventListener('pointerdown', event => event.preventDefault());
  tools.addEventListener('click', () => canvas.focus());
  byId('audio').onclick = () => send('mute', 1, 0);
  byId('pause').onclick = () => send('pause', 1, 0);

  function blurGame() {
    clearPointers();
    send?.('blur', 1, 0);
  }
  function focusGame() {
    if (!document.hidden) send?.('focus', 1, 0);
  }
  window.addEventListener('blur', blurGame);
  window.addEventListener('focus', focusGame);
  window.addEventListener('pagehide', blurGame);
  window.addEventListener('pageshow', focusGame);
  document.addEventListener('visibilitychange', () => document.hidden ? blurGame() : focusGame());
  window.addEventListener('resize', () => {
    if (pointers.size) {
      clearPointers();
      send('reset', 1, 0);
    }
  });

  // Fullscreen the document so touch controls remain available above the canvas.
  const root = document.documentElement;
  const enter = root.requestFullscreen || root.webkitRequestFullscreen;
  const leave = document.exitFullscreen || document.webkitExitFullscreen;
  const isFull = () => Boolean(document.fullscreenElement || document.webkitFullscreenElement);
  fullscreen.hidden = !(enter && leave);
  async function toggleFullscreen() {
    try {
      if (isFull()) await leave.call(document);
      else await enter.call(root);
    } catch {
      notice('浏览器未允许全屏，请在独立窗口中打开游戏。');
    }
    canvas.focus();
  }
  function syncFullscreen() {
    setToggle(fullscreen, isFull(), isFull() ? '退出全屏 (F11)' : '全屏 (F11)');
  }
  fullscreen.onclick = toggleFullscreen;
  for (const type of ['fullscreenchange', 'webkitfullscreenchange']) {
    document.addEventListener(type, syncFullscreen);
  }
  window.addEventListener('keydown', event => {
    if (event.key === 'F11' && !fullscreen.hidden) {
      event.preventDefault();
      event.stopPropagation();
      if (!event.repeat) toggleFullscreen();
    } else if (event.target === canvas && !event.metaKey && !event.ctrlKey && !event.altKey) {
      setTouch(false);
    }
  }, true);

  byId('retry').onclick = () => location.reload();
  function failure(summary, detail, error) {
    if (failed) return;
    failed = true;
    clearTimeout(loadTimer);
    if (error) console.error(error);
    clearPointers();
    tools.hidden = pad.hidden = lesson.hidden = true;
    cover.hidden = false;
    cover.classList.add('failed');
    byId('status').textContent = summary;
    byId('detail').textContent = detail;
    byId('percent').textContent = '';
    byId('retry').hidden = false;
    byId('retry').focus();
  }
  canvas.addEventListener('webglcontextlost', event => {
    event.preventDefault();
    event.stopImmediatePropagation();
    failure('画面已中断', '图形设备暂时不可用，请关闭其他占用显存的页面后重试。');
  }, true);

  let previous = -1;
  function onProgress(current, total) {
    if (ready || failed || current === previous) return;
    previous = current;
    const ratio = total > 0 ? Math.min(1, current / total) : 0;
    byId('percent').textContent = total > 0 ? Math.floor(100 * ratio) + '%'
      : current > 0 ? (current / 1048576).toFixed(1) + ' MB' : '';
    byId('fill').style.width = ratio * 100 + '%';
    byId('status').textContent = ratio === 1 ? '正在入画' : '正在载入';
    if (cover.classList.contains('failed')) {
      cover.classList.remove('failed');
      byId('detail').textContent = '大漠停风第三年，红绳逆风而动。';
    }
    byId('retry').hidden = true;
    clearTimeout(loadTimer);
    loadTimer = setTimeout(() => {
      byId('detail').textContent = '载入时间较长，可继续等待或重试。';
      byId('retry').hidden = false;
      cover.classList.add('failed');
    }, 45000);
  }

  async function start() {
    if (location.protocol === 'file:') {
      failure('请通过网址打开', '请启动本地网页服务，再打开它提供的游戏网址。');
      return;
    }
    if (!window.Engine) {
      failure('引擎载入失败', '请检查网络连接，并确认游戏文件已完整部署。');
      return;
    }
    const missing = Engine.getMissingFeatures({threads: false});
    if (missing.length || !window.WebAssembly || !window.DecompressionStream) {
      failure('浏览器暂不支持', '请用新版 Chrome、Edge、Firefox 或 Safari 打开，启用硬件加速和 WebGL 2。', missing);
      return;
    }
    onProgress(0, 0);
    const engine = new Engine(JSON.parse(byId('config').textContent));
    await engine.startGame({
      canvas,
      onProgress,
      onExit: () => failure('游戏已关闭', '重新载入后可回到标题画面。'),
    });
  }
  start().catch(error => failure('游戏载入失败', '请检查网络连接和可用内存，再重新载入。', error));
})();
