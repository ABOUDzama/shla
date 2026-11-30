// Scripted opponent for the solo live receive test.
// Joins the room the Flutter test created, then sends a move, a reaction,
// and a chat message exactly like a real second phone would.
// Usage: node e2e_opponent.js [serverUrl]
const { io } = require('socket.io-client');
const fs = require('fs');

const URL = process.argv[2] || 'https://elshla-production.onrender.com';
const CODE_FILE = '/tmp/shla_live_solo/room_code.txt';
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
  // Wait for the room code file (up to 100s)
  let code = null;
  for (let i = 0; i < 200 && !code; i++) {
    try { code = fs.readFileSync(CODE_FILE, 'utf8').trim() || null; } catch (_) {}
    if (!code) await wait(500);
  }
  if (!code) { console.log('OPPONENT: no room code file'); process.exit(1); }
  console.log('OPPONENT: joining room', code);

  const s = io(URL, { transports: ['websocket'], forceNew: true, reconnection: false, timeout: 60000 });
  s.on('connect', async () => {
    console.log('OPPONENT: connected', s.id);
    s.emit('join_room', { roomCode: code, playerName: 'الخصم', avatar: null });
  });
  s.on('join_success', async () => {
    console.log('OPPONENT: joined');
  });
  s.on('game_selected', async () => {
    console.log('OPPONENT: game selected, sending move {index: 4} in 2s');
    await wait(2000);
    s.emit('game_move', { roomCode: code, moveData: { index: 4 } });
    console.log('OPPONENT: move sent');
    await wait(2000);
    s.emit('send_reaction', { roomCode: code, emoji: '😂', text: '😂' });
    console.log('OPPONENT: reaction sent');
    await wait(1500);
    s.emit('send_chat_message', { roomCode: code, message: 'يلا بينا', playerName: 'الخصم' });
    // chat also works through the game_move fallback path in older clients;
    // use the canonical event here.
    console.log('OPPONENT: chat sent');
    await wait(4000);
    console.log('OPPONENT: done, leaving');
    s.disconnect();
    process.exit(0);
  });
  s.on('error_message', (e) => { console.log('OPPONENT: error', e); });
  setTimeout(() => { console.log('OPPONENT: timeout'); process.exit(1); }, 180000);
})();
