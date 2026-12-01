// Run: PORT=3000 node server.js & node reconnect_identity_test.js [url]
const { io } = require('socket.io-client');
const url = process.argv[2] || 'http://127.0.0.1:3000';
const mk = () => io(url, { transports: ['websocket'], forceNew: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let fails = 0;
const ok = (c, m) => { console.log((c ? 'PASS ' : 'FAIL ') + m); if (!c) fails++; };
(async () => {
  const host = mk(), a = mk(), b = mk();
  let code, players = [], got = [];
  host.on('room_created', (d) => (code = d.roomCode));
  host.on('players_updated', (d) => (players = d.players));
  await sleep(800);
  host.emit('create_room', { playerName: 'H', avatar: null });
  await sleep(500);
  a.emit('join_room', { roomCode: code, playerName: 'A' });
  await sleep(300);
  b.emit('join_room', { roomCode: code, playerName: 'B' });
  await sleep(500);
  ok(players.map((p) => p.name).join() === 'H,A,B', 'seat order H,A,B: ' + players.map((p) => p.name));
  // A drops
  const oldId = a.id;
  a.disconnect();
  await sleep(500);
  ok(players.map((p) => p.name).join() === 'H,A,B', 'A seat kept during grace');
  // targeted private move to A's old id while A is away
  host.emit('game_move', { roomCode: code, moveData: { type: 'secret', __to: oldId } });
  await sleep(300);
  // A returns on a NEW socket
  const a2 = mk();
  a2.on('game_move', (m) => got.push(m));
  let joined = false;
  a2.on('join_success', () => (joined = true));
  await sleep(600);
  a2.emit('join_room', { roomCode: code, playerName: 'A', lastMoveSeq: 0 });
  await sleep(700);
  ok(joined, 'A rejoined');
  ok(players.map((p) => p.name).join() === 'H,A,B', 'seat order preserved after rejoin: ' + players.map((p) => p.name));
  ok(players[1].id === a2.id, 'A slot carries the new socket id');
  ok(got.some((m) => m.type === 'secret'), 'private move addressed to old id replayed to returning A');
  // B must NOT see the secret on replay
  // Real absence: B drops and does not return -> removed after grace
  b.disconnect();
  await sleep(31500);
  ok(players.map((p) => p.name).join() === 'H,A', 'B removed after grace: ' + players.map((p) => p.name));
  host.emit('close_room', { roomCode: code });
  await sleep(300);
  [host, a2].forEach((s) => s.close());
  console.log(fails ? 'FAILED ' + fails : 'ALL PASS');
  process.exit(fails ? 1 : 0);
})();
