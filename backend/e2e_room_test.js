// E2E smoke test of the Shla room flow against a live server.
// Usage: node e2e_room_test.js [serverUrl]
const { io } = require('socket.io-client');

const URL = process.argv[2] || 'https://elshla-production.onrender.com';
const OPTS = {
  transports: ['websocket'],
  forceNew: true,
  reconnection: false,
  timeout: 60000,
};

const results = [];
function check(name, ok, detail) {
  results.push({ name, ok, detail });
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? '  — ' + detail : ''}`);
}
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
function once(socket, event, ms = 15000) {
  return new Promise((resolve, reject) => {
    const t = setTimeout(() => reject(new Error(`timeout waiting ${event}`)), ms);
    socket.once(event, (data) => { clearTimeout(t); resolve(data); });
  });
}
function connect(name) {
  return new Promise((resolve, reject) => {
    const s = io(URL, OPTS);
    const t = setTimeout(() => reject(new Error(`${name}: connect timeout`)), 70000);
    s.on('connect', () => { clearTimeout(t); resolve(s); });
    s.on('connect_error', (e) => { clearTimeout(t); reject(new Error(`${name}: ${e.message}`)); });
  });
}

(async () => {
  let host, g1, g2, g3;
  try {
    // 1. host connects + creates room
    host = await connect('host');
    const created = once(host, 'room_created');
    const hostPlayers = once(host, 'players_updated');
    host.emit('create_room', { playerName: 'Host', avatar: 'asset:assets/avatars/card_blue.png' });
    const { roomCode } = await created;
    check('host creates room', /^[0-9]{5}$/.test(roomCode), `code ${roomCode}`);
    const hp = await hostPlayers;
    check('host sees 1 player', hp.players.length === 1 && hp.players[0].isHost === true);

    // 2. three guests join (multi-player beyond 2)
    const joinData = [
      ['ضيف١', g => g1 = g],
      ['ضيف٢', g => g2 = g],
      ['ضيف٣', g => g3 = g],
    ];
    for (const [name] of joinData) {
      const s = await connect(name);
      const ok = once(s, 'join_success');
      const pl = once(s, 'players_updated');
      s.emit('join_room', { roomCode, playerName: name, avatar: null });
      await ok;
      await pl;
      if (name === 'ضيف١') g1 = s; else if (name === 'ضيف٢') g2 = s; else g3 = s;
    }
    await wait(500);
    const finalList = await new Promise((resolve) => {
      // ask for fresh state via a no-op: avatar update triggers players_updated
      host.once('players_updated', resolve);
      g3.emit('update_avatar', { roomCode, avatar: 'asset:assets/avatars/card_red.png' });
    });
    check('room holds 4 players (host + 3 guests)', finalList.players.length === 4,
      finalList.players.map(p => p.name).join(','));
    check('avatar update propagates',
      finalList.players.some(p => p.name === 'ضيف٣' && p.avatar && p.avatar.startsWith('asset:')));

    // 3. bad room code rejected
    const sBad = await connect('bad');
    const err = once(sBad, 'error_message');
    sBad.emit('join_room', { roomCode: '99999', playerName: 'x', avatar: null });
    const e = await err;
    check('joining non-existent room rejected', !!e.message, e.message);
    sBad.disconnect();

    // 4. host selects a game, everyone gets game_selected
    const selHost = once(host, 'game_selected');
    const selG1 = once(g1, 'game_selected');
    const selG3 = once(g3, 'game_selected');
    host.emit('select_game', { roomCode, gameName: 'xo' });
    await selHost; await selG1; const sel3 = await selG3;
    check('game_selected broadcast to all', sel3.gameName === 'xo');

    // 5. non-host cannot select a game
    let guestSaw = false;
    g1.once('game_selected', () => { guestSaw = true; });
    g1.emit('select_game', { roomCode, gameName: 'quiz' });
    await wait(1500);
    check('non-host select_game ignored', !guestSaw);

    // 6. game_move relay (sender excluded)
    const mvG2 = once(g2, 'game_move');
    let hostGotMove = false;
    host.once('game_move', () => { hostGotMove = true; });
    host.emit('game_move', { roomCode, moveData: { cell: 4, mark: 'X' } });
    const mv = await mvG2;
    await wait(500);
    check('game_move relayed to others', mv.cell === 4);
    check('game_move NOT echoed to sender', !hostGotMove);

    // 7. ludo/gobblet/seega specific relays
    const lu = once(g1, 'ludo_dice_rolled');
    host.emit('ludo_dice_rolled', { roomCode, diceValue: 6 });
    check('ludo_dice_rolled relayed', (await lu).diceValue === 6);
    const gb = once(g2, 'gobblet_state_updated');
    g1.emit('gobblet_state_updated', { roomCode, moveData: { board: [1, 2, 3] } });
    check('gobblet_state_updated relayed', Array.isArray((await gb).board));
    const sg = once(host, 'seega_state_updated');
    g2.emit('seega_state_updated', { roomCode, moveData: { grid: 'x' } });
    check('seega_state_updated relayed', (await sg).grid === 'x');

    // 8. chat to everyone including sender
    const chatHost = once(host, 'receive_chat_message');
    const chatG1 = once(g1, 'receive_chat_message');
    g3.emit('send_chat_message', { roomCode, message: 'أهلا', playerName: 'ضيف٣' });
    const ch = await chatHost;
    await chatG1;
    check('chat broadcast incl. sender', ch.message === 'أهلا' && ch.playerName === 'ضيف٣');

    // 8b. reaction relay (receive_reaction, sender excluded)
    const rx = once(g2, 'receive_reaction');
    let hostEcho = false;
    host.once('receive_reaction', () => { hostEcho = true; });
    host.emit('send_reaction', { roomCode, emoji: '🔥', text: '🔥' });
    const rxData = await rx;
    await wait(400);
    check('reaction relayed as receive_reaction', rxData.emoji === '🔥');
    check('reaction NOT echoed to sender', !hostEcho);

    // 9. webrtc signaling relay
    const sig = once(g1, 'webrtc_offer');
    host.emit('webrtc_offer', { roomCode, offer: { sdp: 'x' }, callerId: host.id });
    check('webrtc_offer relayed', !!(await sig).offer);

    // 10. guest leaves -> player_left + players_updated on host
    const left = once(host, 'player_left');
    g3.disconnect();
    const lf = await left;
    check('guest disconnect -> player_left', (lf.players || []).length === 3, lf.message);

    // 11. reset_game broadcast
    const rst = once(g1, 'reset_game');
    host.emit('reset_game', { roomCode });
    await rst;
    check('reset_game broadcast', true);

    // 12. host leaves -> room_closed for everyone, room deleted
    const closed = once(g1, 'room_closed');
    const closed2 = once(g2, 'room_closed');
    host.disconnect();
    await closed; await closed2;
    check('host disconnect -> room_closed for guests', true);
    const sLate = await connect('late');
    const lateErr = once(sLate, 'error_message');
    sLate.emit('join_room', { roomCode, playerName: 'late', avatar: null });
    await lateErr;
    check('room deleted after host left', true);
    sLate.disconnect();
    g1.disconnect(); g2.disconnect();
  } catch (e) {
    check('run completed', false, e.message);
  } finally {
    for (const s of [host, g1, g2, g3]) { try { s && s.disconnect(); } catch (_) {} }
  }

  const fails = results.filter(r => !r.ok).length;
  console.log(`\n${results.length - fails}/${results.length} checks passed against ${URL}`);
  process.exit(fails ? 1 : 0);
})();
