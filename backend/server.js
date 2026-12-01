const express = require('express');
const http = require('http');
const { Server } = require('socket.io');
const cors = require('cors');

const app = express();
app.use(cors());

const server = http.createServer(app);

const io = new Server(server, {
    cors: {
        origin: "*",
        methods: ["GET", "POST"]
    },
    // Mobile networks stall briefly all the time (app backgrounded, cell
    // handoff, event-loop hiccup). The default 20s ping timeout kills those
    // connections; tolerate a minute and let the reconnect + host-grace
    // logic handle the rest.
    pingInterval: 10000,
    pingTimeout: 60000
});

const PORT = process.env.PORT || 3000;

const rooms = {};
const crypto = require('crypto');

// Unguessable per-seat resume credential. It is returned only to the socket
// that owns the seat (room_created / join_success) and is never part of any
// broadcast roster, so a same-name stranger cannot reclaim a seat or read
// its private replay.
function newResumeToken() {
    return crypto.randomBytes(24).toString('hex');
}
function bindToken(room, entry) {
    room.resume = room.resume || {};
    const token = newResumeToken();
    room.resume[token] = entry;
    return token;
}
function tokenEntry(room, token) {
    if (typeof token !== 'string' || token.length < 32) return null;
    const e = room.resume && room.resume[token];
    return e && room.players.includes(e) ? e : null;
}

function generateRoomCode() {
    return Math.floor(10000 + Math.random() * 90000).toString();
}

io.on('connection', (socket) => {
    console.log(`User connected: ${socket.id}`);

    // Create a room - host can have avatar
    socket.on('create_room', ({ playerName, avatar }) => {
        let roomCode = generateRoomCode();
        while (rooms[roomCode]) {
            roomCode = generateRoomCode();
        }

        rooms[roomCode] = {
            host: socket.id,
            moveSeq: 0,
            moveLog: [],
            players: [
                {
                    id: socket.id,
                    name: playerName,
                    avatar: avatar || null,
                    isHost: true
                }
            ],
            game: null
        };

        socket.join(roomCode);
        socket.roomCode = roomCode;
        console.log(`Room ${roomCode} created by ${playerName}`);
        socket.emit('room_created', {
            roomCode,
            resumeToken: bindToken(rooms[roomCode], rooms[roomCode].players[0])
        });

        // Send updated player list to all in room
        io.to(roomCode).emit('players_updated', {
            players: rooms[roomCode].players
        });
    });

    // Join a room - guests can have avatars too
    socket.on('join_room', ({ roomCode, playerName, avatar, lastMoveSeq, resumeToken }) => {
        const room = rooms[roomCode];
        // Replay moves this client missed while it was reconnecting.
        // alsoAs: a reclaimed seat's previous socket id, so private moves
        // targeted at the old id still reach the rejoining client.
        const replayMissedMoves = (alsoAs) => {
            const since = parseInt(lastMoveSeq) || 0;
            if (room && room.moveLog) {
                const n = room.moveLog.filter((m) => (m.__seq || 0) > (parseInt(lastMoveSeq) || 0)).length;
                console.log('REPLAY', roomCode, 'since', lastMoveSeq, 'count', n);
                room.moveLog
                    .filter((m) => (m.__seq || 0) > since)
                    // Targeted moves (__to) are private: replay them only to
                    // their addressee.
                    .filter((m) => !m.__to || m.__to === socket.id || (alsoAs && m.__to === alsoAs))
                    .forEach((m) => socket.emit('game_move', m));
            }
        };
        if (room) {
            // Host reclaiming the room within the disconnect grace window:
            // same name, host currently marked disconnected. Phones drop
            // connections constantly, so the reconnect (new socket id)
            // adopts the host seat instead of finding a deleted room.
            const tokenSeat = tokenEntry(room, resumeToken);
            if (tokenSeat && tokenSeat.isHost) {
                const oldHost = tokenSeat;
                const oldHostId = oldHost.id;
                room.host = socket.id;
                room.hostDisconnected = false;
                clearTimeout(room.hostGraceTimer);
                oldHost.id = socket.id;
                if (avatar) oldHost.avatar = avatar;
                socket.join(roomCode);
                socket.roomCode = roomCode;
                console.log(`${oldHost.name} reclaimed host of room ${roomCode}`);
                io.to(roomCode).emit('players_updated', { players: room.players });
                replayMissedMoves(oldHostId);
                socket.emit('join_success', { roomCode, resumeToken });
                return;
            }

            // Guest reclaiming within the disconnect grace window: same
            // name, entry still parked as disconnected. Phones drop
            // connections constantly, so the reconnect (new socket id)
            // adopts the SAME slot instead of landing at the end of the
            // list and stealing someone's seat / becoming a spectator.
            const returning = (tokenSeat && !tokenSeat.isHost) ? tokenSeat : null;
            if (returning) {
                const oldId = returning.id;
                returning.id = socket.id;
                delete returning.disconnectedAt;
                if (avatar) returning.avatar = avatar;
                if (room.guestGraceTimers && room.guestGraceTimers[oldId]) {
                    clearTimeout(room.guestGraceTimers[oldId]);
                    delete room.guestGraceTimers[oldId];
                }
                socket.join(roomCode);
                socket.roomCode = roomCode;
                console.log(`${playerName} reclaimed their seat in room ${roomCode}`);
                io.to(roomCode).emit('players_updated', { players: room.players });
                replayMissedMoves(oldId);
                socket.emit('join_success', { roomCode, resumeToken });
                return;
            }

            // Check if player already in room (reconnect)
            let seat = room.players.find(p => p.id === socket.id);
            if (!seat) {
                seat = {
                    id: socket.id,
                    name: playerName,
                    avatar: avatar || null,
                    isHost: false
                };
                room.players.push(seat);
            }
            const seatToken = bindToken(room, seat);

            socket.join(roomCode);
            socket.roomCode = roomCode;
            console.log(`${playerName} joined room ${roomCode}. Total: ${room.players.length}`);

            // Notify all players in the room
            io.to(roomCode).emit('players_updated', {
                players: room.players
            });

            replayMissedMoves();
            socket.emit('join_success', { roomCode, resumeToken: seatToken });
        } else {
            socket.emit('error_message', { message: 'الغرفة غير موجودة.' });
        }
    });

    // Update avatar (can be called after joining)
    socket.on('update_avatar', ({ roomCode, avatar }) => {
        const room = rooms[roomCode];
        if (room) {
            const player = room.players.find(p => p.id === socket.id);
            if (player) {
                player.avatar = avatar;
                io.to(roomCode).emit('players_updated', {
                    players: room.players
                });
            }
        }
    });

    // Host selects a game and starts
    socket.on('select_game', ({ roomCode, gameName }) => {
        const room = rooms[roomCode];
        if (room && room.host === socket.id) {
            room.game = gameName;
            console.log(`Game ${gameName} selected for room ${roomCode}`);
            io.to(roomCode).emit('game_selected', { gameName });
        }
    });

    // Forward general game moves. Each move gets a per-room sequence number
    // and is kept in a short rolling log, so a client that was mid-reconnect
    // when the move was relayed can ask for what it missed (see join_room).
    // Without this, one dropped move silently desyncs the two phones forever.
    socket.on('game_move', ({ roomCode, moveData }) => {
        const room = rooms[roomCode];
        if (room && moveData && typeof moveData === 'object') {
            // Idempotency: clients resend unacked moves after a reconnect
            // (a send racing a transport close is lost silently). The
            // client-stamped __moveId makes resends safe: ack again, never
            // relay twice.
            const mid = moveData.__moveId;
            if (mid != null) {
                room.seenMoves = room.seenMoves || [];
                const seenIdx = room.seenMoves.findIndex((e) => e.id === mid);
                if (seenIdx >= 0) {
                    socket.emit('move_ack', { __seq: room.seenMoves[seenIdx].seq, __moveId: mid });
                    return;
                }
                room.seenMoves.push({ id: mid, seq: room.moveSeq + 1 });
                if (room.seenMoves.length > 500) room.seenMoves.shift();
            }
            room.moveSeq = (room.moveSeq || 0) + 1;
            moveData.__seq = room.moveSeq;
            room.moveLog = room.moveLog || [];
            room.moveLog.push(moveData);
            if (room.moveLog.length > 100) room.moveLog.shift();
            // The relay excludes the sender, so it never sees its own seq;
            // ack it separately or its next rejoin would replay its own
            // moves back and corrupt its board.
            socket.emit('move_ack', { __seq: moveData.__seq, __moveId: mid });
        }
        console.log('MOVE', roomCode, JSON.stringify(moveData));
        // A move addressed with __to goes ONLY to that socket (and only if it
        // is in this room). Used for secrets such as the pictionary word.
        if (moveData && typeof moveData.__to === 'string') {
            const target = moveData.__to;
            if (room && room.players.some((p) => p.id === target)) {
                io.to(target).emit('game_move', moveData);
            }
            return;
        }
        socket.to(roomCode).emit('game_move', moveData);
    });

    // Ludo specific events
    socket.on('ludo_dice_rolled', ({ roomCode, diceValue }) => {
        socket.to(roomCode).emit('ludo_dice_rolled', { diceValue });
    });

    socket.on('ludo_state_updated', ({ roomCode, moveData }) => {
        socket.to(roomCode).emit('ludo_state_updated', moveData);
    });

    // Gobblet specific events
    socket.on('gobblet_state_updated', ({ roomCode, moveData }) => {
        socket.to(roomCode).emit('gobblet_state_updated', moveData);
    });

    // Seega specific events
    socket.on('seega_state_updated', ({ roomCode, moveData }) => {
        socket.to(roomCode).emit('seega_state_updated', moveData);
    });

    // Voice Chat (WebRTC Signaling) Events
    socket.on('webrtc_offer', ({ roomCode, offer, callerId }) => {
        socket.to(roomCode).emit('webrtc_offer', { offer, callerId });
    });

    socket.on('webrtc_answer', ({ roomCode, answer, callerId }) => {
        socket.to(roomCode).emit('webrtc_answer', { answer, callerId });
    });

    socket.on('webrtc_ice_candidate', ({ roomCode, candidate, callerId }) => {
        socket.to(roomCode).emit('webrtc_ice_candidate', { candidate, callerId });
    });

    // In-game reactions (emoji bursts during play). The app listens on
    // 'receive_reaction'; without this relay reactions never left the
    // sender's device.
    socket.on('send_reaction', (payload = {}) => {
        const roomCode = payload.roomCode || payload.room || socket.roomCode;
        const emoji = payload.emoji ?? payload.text;
        if (roomCode && emoji != null && rooms[roomCode]) {
            socket.to(roomCode).emit('receive_reaction', {
                emoji,
                text: emoji,
                senderId: socket.id
            });
        }
    });

    // Chat System
    socket.on('send_chat_message', ({ roomCode, message, playerName }) => {
        io.to(roomCode).emit('receive_chat_message', {
            message,
            playerName,
            senderId: socket.id,
            timestamp: new Date().toISOString()
        });
    });

    socket.on('reset_game', ({ roomCode }) => {
        io.to(roomCode).emit('reset_game');
    });

    // Handle player returning to room
    socket.on('player_returned', ({ roomCode, playerName }) => {
        io.to(roomCode).emit('player_returned_msg', {
            message: `عاد اللاعب "${playerName}" إلى غرفة الانتظار.`
        });
    });

    // Explicit close (host) / leave (guest) from the room screen.
    // Without this the app-wide socket stayed connected, so 'leaving' a
    // room kept the player in it and 'closing' never told the guests.
    socket.on('close_room', ({ roomCode } = {}) => {
        const code = roomCode || socket.roomCode;
        const room = code && rooms[code];
        if (!room) return;

        const leaving = room.players.find(p => p.id === socket.id);
        const leavingName = leaving ? leaving.name : 'لاعب';

        // The host seat can be reclaimed on a new socket id (see join_room),
        // but socket churn can also drop the roster entry. Fall back to the
        // seat flag and the remembered host name so a host close still closes.
        // Never decided by display name: names are visible to every member,
        // so a same-name client must not be able to close the room.
        const isHostSeat = room.host === socket.id || (leaving && leaving.isHost);

        if (isHostSeat) {
            // socket.to: the host initiated the close, only guests need it
            socket.to(code).emit('room_closed', {
                message: `👑 أغلق المضيف "${leavingName}" الغرفة. انتهت الجلسة.`
            });
            socket.leave(code);
            socket.roomCode = null;
            clearTimeout(room.hostGraceTimer);
            delete rooms[code];
            console.log(`Room ${code} closed by host ${leavingName}`);
        } else {
            room.players = room.players.filter(p => p.id !== socket.id);
            socket.leave(code);
            socket.roomCode = null;
            io.to(code).emit('player_left', {
                message: `👋 غادر "${leavingName}" الغرفة.`,
                players: room.players
            });
            io.to(code).emit('players_updated', { players: room.players });
            console.log(`${leavingName} left room ${code}. Total: ${room.players.length}`);
        }
    });

    // Handle disconnect
    socket.on('disconnect', () => {
        console.log(`User disconnected: ${socket.id}`);
        const roomCode = socket.roomCode;
        if (roomCode && rooms[roomCode]) {
            const room = rooms[roomCode];
            const wasHost = room.host === socket.id;

            // Find the leaving player's name BEFORE removing
            const leavingPlayer = room.players.find(p => p.id === socket.id);
            const leavingName = leavingPlayer ? leavingPlayer.name : 'لاعب';
            // A stale socket whose seat was already reclaimed on a newer
            // connection (resume token) owns nothing any more.
            if (!leavingPlayer && !wasHost) return;

            // Host disconnect with guests present: 20s grace period. The
            // room and the host seat survive so a reconnect can reclaim
            // them (see join_room) instead of ending everyone's session.
            // Grace even when the host is momentarily alone: peers often
            // drop together (same network blip / server hiccup), and a
            // rejoining guest needs the room to still be there.
            if (wasHost) {
                room.hostDisconnected = true;
                room.hostName = leavingName;
                io.to(roomCode).emit('host_disconnected', {
                    message: `⏳ المضيف "${leavingName}" انقطع مؤقتًا...`
                });
                clearTimeout(room.hostGraceTimer);
                room.hostGraceTimer = setTimeout(() => {
                    if (rooms[roomCode] && rooms[roomCode].hostDisconnected) {
                        io.to(roomCode).emit('room_closed', {
                            message: `👑 غادر المضيف "${leavingName}" الغرفة. انتهت الجلسة.`
                        });
                        delete rooms[roomCode];
                    }
                }, 20000);
                return;
            }

            // Guest disconnect: 30s grace instead of instant removal. The
            // entry keeps its slot (seat order is turn order in the games),
            // a reconnecting client adopts it via join_room, and only a
            // real absence removes it.
            if (leavingPlayer) {
                leavingPlayer.disconnectedAt = Date.now();
            }
            io.to(roomCode).emit('player_disconnected', {
                message: `⏳ "${leavingName}" انقطع مؤقتًا...`,
                players: room.players
            });
            io.to(roomCode).emit('players_updated', { players: room.players });

            room.guestGraceTimers = room.guestGraceTimers || {};
            const droppedId = socket.id;
            room.guestGraceTimers[droppedId] = setTimeout(() => {
                const r = rooms[roomCode];
                if (!r) return;
                if (r.guestGraceTimers) delete r.guestGraceTimers[droppedId];
                const still = r.players.find(p => p.id === droppedId && p.disconnectedAt);
                if (!still) return; // reclaimed meanwhile
                r.players = r.players.filter(p => p.id !== droppedId);
                if (r.players.length === 0) {
                    io.to(roomCode).emit('room_closed', {
                        message: `👑 غادر المضيف "${leavingName}" الغرفة. انتهت الجلسة.`
                    });
                    delete rooms[roomCode];
                } else {
                    io.to(roomCode).emit('player_left', {
                        message: `👋 غادر "${leavingName}" الغرفة.`,
                        players: r.players
                    });
                    io.to(roomCode).emit('players_updated', { players: r.players });
                }
            }, 30000);
        }
    });
});

server.listen(PORT, '0.0.0.0', () => {
    console.log(`Server running on port ${PORT}`);
});
