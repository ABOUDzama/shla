// Run: PORT=3000 node server.js & node reconnect_identity_test.js [url]
const { io } = require('socket.io-client');
const url = process.argv[2] || 'http://127.0.0.1:3000';
const mk = () => io(url, { transports: ['websocket'], forceNew: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
let fails = 0;
const ok = (c, m) => { console.log((c ? 'PASS ' : 'FAIL ') + m); if (!c) fails++; };
const names = (ps) => ps.map((p) => p.name).join();
(async () => {
  const host = mk(), a = mk(), b = mk();
  let code, hostTok, aTok, players = [];
  host.on('room_created', (d) => { code = d.roomCode; hostTok = d.resumeToken; });
  host.on('players_updated', (d) => (players = d.players));
  let rosterLeak = false;
  host.onAny((_, d) => { if (JSON.stringify(d || '').includes('resumeToken') && !(d && d.roomCode)) rosterLeak = true; });
  a.on('join_success', (d) => (aTok = d.resumeToken));
  await sleep(800);
  host.emit('create_room', { playerName: 'H', avatar: null });
  await sleep(500);
  a.emit('join_room', { roomCode: code, playerName: 'A' });
  await sleep(300);
  b.emit('join_room', { roomCode: code, playerName: 'B' });
  await sleep(500);
  ok(names(players) === 'H,A,B', 'seat order H,A,B');
  ok(typeof aTok === 'string' && aTok.length >= 32, 'guest got a resume token');
  ok(!JSON.stringify(players).includes('resumeToken') && !rosterLeak, 'token not in any roster broadcast');

  // A drops; a private move is addressed to A's old id
  const oldId = a.id;
  a.disconnect();
  await sleep(500);
  host.emit('game_move', { roomCode: code, moveData: { type: 'secret', __to: oldId } });
  await sleep(300);

  // --- attacker: same display name, no token / wrong token ---
  const x = mk(), y = mk(); const gotX = [], gotY = [];
  x.on('game_move', (m) => gotX.push(m));
  y.on('game_move', (m) => gotY.push(m));
  await sleep(600);
  x.emit('join_room', { roomCode: code, playerName: 'A', lastMoveSeq: 0 });
  y.emit('join_room', { roomCode: code, playerName: 'A', lastMoveSeq: 0, resumeToken: 'f'.repeat(48) });
  await sleep(700);
  ok(!gotX.some((m) => m.type === 'secret') && !gotY.some((m) => m.type === 'secret'), 'same-name strangers get NO private replay');
  const origSeat = players[1];
  ok(origSeat && origSeat.id !== x.id && origSeat.id !== y.id, 'strangers did not take the parked seat');
  // attacker pretending to be the host cannot close the room
  const z = mk(); await sleep(500);
  z.emit('join_room', { roomCode: code, playerName: 'H' });
  await sleep(300);
  z.emit('close_room', { roomCode: code });
  await sleep(400);
  host.emit('game_move', { roomCode: code, moveData: { type: 'ping-alive' } });
  let hostStillThere = false;
  x.on('game_move', (m) => { if (m.type === 'ping-alive') hostStillThere = true; });
  await sleep(400);
  ok(hostStillThere, 'same-name stranger cannot close the room');

  // --- legit A returns with the credential on a NEW socket ---
  const a2 = mk(); const got = [];
  a2.on('game_move', (m) => got.push(m));
  await sleep(600);
  a2.emit('join_room', { roomCode: code, playerName: 'A', lastMoveSeq: 0, resumeToken: aTok });
  await sleep(700);
  ok(players.find((p) => p.id === a2.id) && names(players).split(',')[1] === 'A', 'legit A reclaims the SAME slot (index 1)');
  ok(got.some((m) => m.type === 'secret'), 'legit A receives the private move addressed to the old id');

  // --- reclaim BEFORE the server noticed the old socket (undetected drop) ---
  const a3 = mk(); await sleep(600);
  a3.emit('join_room', { roomCode: code, playerName: 'A', resumeToken: aTok });
  await sleep(500);
  ok(players.filter((p) => p.name === 'A' && p.id === a3.id).length === 1, 'token reclaim works while old socket still looks alive');
  a2.disconnect(); await sleep(600);
  ok(players.some((p) => p.id === a3.id), 'stale old socket disconnect does not evict the reclaimed seat');

  // --- real absence: B never returns -> removed after grace ---
  b.disconnect();
  await sleep(31500);
  ok(!names(players).includes('B'), 'B removed after grace');
  host.emit('close_room', { roomCode: code });
  await sleep(300);
  [host, x, y, z, a3].forEach((s) => s.close());
  console.log(fails ? 'FAILED ' + fails : 'ALL PASS');
  process.exit(fails ? 1 : 0);
})();
