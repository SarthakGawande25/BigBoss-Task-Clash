package com.bigboss.arena3d;

import android.content.res.AssetManager;
import android.util.Base64;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.NetworkInterface;
import java.net.ServerSocket;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Enumeration;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Random;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.ScheduledExecutorService;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Embedded HTTP + RFC-6455 WebSocket server running directly inside the Android APK.
 * Serves the bundled Three.js 3D game from assets/ and hosts real-time 1v1 / 2v2
 * Wi-Fi LAN & room-code multiplayer with zero external dependencies.
 */
public class EmbeddedServer {
    private static final int TARGET_ROUNDS = 3;
    private static final double MAP_HALF = 68.0;
    private static final String[] CHARACTER_IDS = {"sid", "sana", "asim", "hina", "munna", "elvish", "stan", "abdu"};
    private static final Map<String, String> BOT_NAMES = new HashMap<>();
    private static final double[][][] SPAWN_POINTS = {
            {{-30, 28, -0.82}, {-22, 34, -0.64}}, // blue
            {{30, -28, 2.32}, {22, -34, 2.50}},   // red
    };
    private static final Object[][] PICKUP_SPOTS = {
            {0.0, 22.0, "medkit"},
            {0.0, -18.0, "shield"},
            {26.0, 18.0, "energy"},
            {-28.0, -16.0, "medkit"},
            {36.0, 4.0, "shield"},
            {-38.0, 6.0, "energy"},
            {8.0, 0.0, "airdrop"},
            {-16.0, -34.0, "shield"},
            {18.0, 34.0, "medkit"},
    };

    static {
        BOT_NAMES.put("sid", "SID-BOT");
        BOT_NAMES.put("sana", "SANA-BOT");
        BOT_NAMES.put("asim", "ASIM-BOT");
        BOT_NAMES.put("hina", "HINA-BOT");
        BOT_NAMES.put("munna", "MUNNA-BOT");
        BOT_NAMES.put("elvish", "ELVISH-BOT");
        BOT_NAMES.put("stan", "STAN-BOT");
        BOT_NAMES.put("abdu", "ABDU-BOT");
    }

    private final AssetManager assets;
    private final ExecutorService pool = Executors.newCachedThreadPool();
    private final ScheduledExecutorService ticker = Executors.newSingleThreadScheduledExecutor();
    private final ConcurrentHashMap<String, WsClient> clients = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<String, Room> rooms = new ConcurrentHashMap<>();
    private final AtomicInteger clientSeq = new AtomicInteger(1);
    private final AtomicInteger tickCount = new AtomicInteger(0);
    private final Random rng = new Random();

    private ServerSocket serverSocket;
    private volatile boolean running = false;
    private int port = 3000;

    public EmbeddedServer(AssetManager assets) {
        this.assets = assets;
    }

    public int start() throws IOException {
        for (int candidate : new int[]{3000, 3001, 8080, 0}) {
            try {
                serverSocket = new ServerSocket(candidate, 50, InetAddress.getByName("0.0.0.0"));
                port = serverSocket.getLocalPort();
                break;
            } catch (IOException ignored) {
            }
        }
        if (serverSocket == null) {
            throw new IOException("Unable to bind embedded server port");
        }
        running = true;
        pool.execute(this::acceptLoop);
        ticker.scheduleAtFixedRate(this::tickRooms, 100, 100, TimeUnit.MILLISECONDS);
        return port;
    }

    public int getPort() {
        return port;
    }

    public void stop() {
        running = false;
        ticker.shutdownNow();
        try {
            if (serverSocket != null) serverSocket.close();
        } catch (IOException ignored) {
        }
        for (WsClient c : clients.values()) closeClient(c);
        pool.shutdownNow();
    }

    private void acceptLoop() {
        while (running) {
            try {
                Socket sock = serverSocket.accept();
                sock.setTcpNoDelay(true);
                pool.execute(() -> handleConnection(sock));
            } catch (IOException e) {
                if (!running) break;
            }
        }
    }

    private void handleConnection(Socket sock) {
        try {
            BufferedInputStream in = new BufferedInputStream(sock.getInputStream());
            OutputStream out = sock.getOutputStream();

            String requestLine = readLineAscii(in);
            if (requestLine == null || requestLine.isEmpty()) {
                sock.close();
                return;
            }
            String[] parts = requestLine.split(" ");
            if (parts.length < 2) {
                sock.close();
                return;
            }
            String rawPath = parts[1];
            int qIdx = rawPath.indexOf('?');
            String path = qIdx >= 0 ? rawPath.substring(0, qIdx) : rawPath;

            Map<String, String> headers = new HashMap<>();
            String line;
            while ((line = readLineAscii(in)) != null && !line.isEmpty()) {
                int colon = line.indexOf(':');
                if (colon > 0) {
                    headers.put(line.substring(0, colon).trim().toLowerCase(Locale.US),
                            line.substring(colon + 1).trim());
                }
            }

            if ("websocket".equalsIgnoreCase(headers.get("upgrade"))) {
                String wsKey = headers.get("sec-websocket-key");
                if (wsKey == null) {
                    sock.close();
                    return;
                }
                MessageDigest sha1 = MessageDigest.getInstance("SHA-1");
                String accept = Base64.encodeToString(
                        sha1.digest((wsKey + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11").getBytes(StandardCharsets.UTF_8)),
                        Base64.NO_WRAP);
                String resp = "HTTP/1.1 101 Switching Protocols\r\n" +
                        "Upgrade: websocket\r\n" +
                        "Connection: Upgrade\r\n" +
                        "Sec-WebSocket-Accept: " + accept + "\r\n\r\n";
                out.write(resp.getBytes(StandardCharsets.UTF_8));
                out.flush();
                handleWebSocket(sock, in, out);
                return;
            }

            handleHttp(path, out);
            sock.close();
        } catch (Exception ignored) {
            try {
                sock.close();
            } catch (IOException ignored2) {
            }
        }
    }

    private void handleHttp(String path, OutputStream out) throws IOException {
        if ("/favicon.ico".equals(path)) {
            writeHttp(out, "204 No Content", "text/plain", new byte[0], "no-cache");
            return;
        }
        if ("/api/info".equals(path)) {
            JSONArray ips = new JSONArray();
            JSONArray urls = new JSONArray();
            for (String ip : getLocalIps()) {
                ips.put(ip);
                urls.put("http://" + ip + ":" + port);
            }
            JSONObject obj = new JSONObject();
            try {
                obj.put("name", "Big Boss 3D");
                obj.put("port", port);
                obj.put("localIps", ips);
                obj.put("lanUrls", urls);
                obj.put("roomCount", rooms.size());
                obj.put("onlinePlayers", clients.size());
            } catch (Exception ignored) {
            }
            writeHttp(out, "200 OK", "application/json; charset=utf-8",
                    obj.toString().getBytes(StandardCharsets.UTF_8), "no-store");
            return;
        }
        if ("/api/rooms".equals(path)) {
            JSONObject obj = new JSONObject();
            try {
                obj.put("rooms", getPublicRoomsSummary());
            } catch (Exception ignored) {
            }
            writeHttp(out, "200 OK", "application/json; charset=utf-8",
                    obj.toString().getBytes(StandardCharsets.UTF_8), "no-store");
            return;
        }

        String rel = "/".equals(path) ? "index.html" : path.replaceFirst("^/+", "");
        if (rel.contains("..")) {
            writeHttp(out, "403 Forbidden", "text/plain", "Forbidden".getBytes(StandardCharsets.UTF_8), "no-cache");
            return;
        }

        try (InputStream is = assets.open(rel)) {
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            byte[] buf = new byte[8192];
            int n;
            while ((n = is.read(buf)) != -1) bos.write(buf, 0, n);
            writeHttp(out, "200 OK", mimeType(rel), bos.toByteArray(), "no-cache");
        } catch (IOException e) {
            writeHttp(out, "404 Not Found", "text/plain", "Not found".getBytes(StandardCharsets.UTF_8), "no-cache");
        }
    }

    private void writeHttp(OutputStream out, String status, String mime, byte[] body, String cache) throws IOException {
        String header = "HTTP/1.1 " + status + "\r\n" +
                "Content-Type: " + mime + "\r\n" +
                "Content-Length: " + body.length + "\r\n" +
                "Access-Control-Allow-Origin: *\r\n" +
                "Cache-Control: " + cache + "\r\n" +
                "Connection: close\r\n\r\n";
        out.write(header.getBytes(StandardCharsets.UTF_8));
        if (body.length > 0) out.write(body);
        out.flush();
    }

    private String mimeType(String path) {
        String p = path.toLowerCase(Locale.US);
        if (p.endsWith(".html")) return "text/html; charset=utf-8";
        if (p.endsWith(".js") || p.endsWith(".mjs")) return "application/javascript; charset=utf-8";
        if (p.endsWith(".css")) return "text/css; charset=utf-8";
        if (p.endsWith(".json")) return "application/json; charset=utf-8";
        if (p.endsWith(".svg")) return "image/svg+xml";
        if (p.endsWith(".png")) return "image/png";
        return "application/octet-stream";
    }

    private String readLineAscii(InputStream in) throws IOException {
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        int b;
        while ((b = in.read()) != -1) {
            if (b == '\n') break;
            if (b != '\r') bos.write(b);
            if (bos.size() > 8192) throw new IOException("Header too long");
        }
        if (b == -1 && bos.size() == 0) return null;
        return bos.toString("UTF-8");
    }

    private void handleWebSocket(Socket sock, InputStream in, OutputStream out) {
        WsClient client = new WsClient("p_" + clientSeq.getAndIncrement(), sock, out);
        clients.put(client.id, client);

        try {
            JSONObject welcome = new JSONObject();
            welcome.put("type", "welcome");
            welcome.put("id", client.id);
            welcome.put("rooms", getPublicRoomsSummary());
            sendJson(client, welcome);

            while (!client.closed) {
                int b0 = in.read();
                if (b0 == -1) break;
                int b1 = in.read();
                if (b1 == -1) break;
                int opcode = b0 & 0x0F;
                boolean masked = (b1 & 0x80) != 0;
                long len = b1 & 0x7F;
                if (len == 126) {
                    int hi = in.read();
                    int lo = in.read();
                    if (hi == -1 || lo == -1) break;
                    len = ((hi & 0xFF) << 8) | (lo & 0xFF);
                } else if (len == 127) {
                    len = 0;
                    for (int i = 0; i < 8; i++) {
                        int v = in.read();
                        if (v == -1) break;
                        len = (len << 8) | (v & 0xFF);
                    }
                }
                if (len > 1024 * 1024) break;
                byte[] mask = new byte[4];
                if (masked) readFully(in, mask);
                byte[] payload = new byte[(int) len];
                readFully(in, payload);
                if (masked) {
                    for (int i = 0; i < payload.length; i++) payload[i] ^= mask[i & 3];
                }

                if (opcode == 0x8) break;
                if (opcode == 0x9) {
                    sendFrame(client, payload, 0xA);
                    continue;
                }
                if (opcode == 0x1) {
                    String txt = new String(payload, StandardCharsets.UTF_8);
                    try {
                        handleMessage(client, new JSONObject(txt));
                    } catch (Exception ignored) {
                    }
                }
            }
        } catch (Exception ignored) {
        } finally {
            closeClient(client);
        }
    }

    private void readFully(InputStream in, byte[] buf) throws IOException {
        int off = 0;
        while (off < buf.length) {
            int r = in.read(buf, off, buf.length - off);
            if (r == -1) throw new IOException("EOF");
            off += r;
        }
    }

    private synchronized void sendFrame(WsClient client, byte[] payload, int opcode) {
        if (client.closed) return;
        try {
            ByteArrayOutputStream bos = new ByteArrayOutputStream(payload.length + 10);
            bos.write(0x80 | opcode);
            int len = payload.length;
            if (len < 126) {
                bos.write(len);
            } else if (len < 65536) {
                bos.write(126);
                bos.write((len >> 8) & 0xFF);
                bos.write(len & 0xFF);
            } else {
                bos.write(127);
                for (int i = 7; i >= 0; i--) bos.write((len >> (8 * i)) & 0xFF);
            }
            bos.write(payload);
            synchronized (client.out) {
                client.out.write(bos.toByteArray());
                client.out.flush();
            }
        } catch (IOException e) {
            closeClient(client);
        }
    }

    private void sendJson(WsClient client, JSONObject obj) {
        sendFrame(client, obj.toString().getBytes(StandardCharsets.UTF_8), 0x1);
    }

    private void broadcastRoom(Room room, JSONObject obj, String excludeId) {
        byte[] data = obj.toString().getBytes(StandardCharsets.UTF_8);
        for (String cid : new ArrayList<>(room.connections)) {
            if (cid.equals(excludeId)) continue;
            WsClient c = clients.get(cid);
            if (c != null) sendFrame(c, data, 0x1);
        }
    }

    private void closeClient(WsClient c) {
        if (c.closed) return;
        c.closed = true;
        leaveRoom(c);
        clients.remove(c.id);
        try {
            c.socket.close();
        } catch (IOException ignored) {
        }
    }

    private List<String> getLocalIps() {
        List<String> ips = new ArrayList<>();
        try {
            Enumeration<NetworkInterface> nics = NetworkInterface.getNetworkInterfaces();
            while (nics.hasMoreElements()) {
                NetworkInterface nic = nics.nextElement();
                if (!nic.isUp() || nic.isLoopback()) continue;
                Enumeration<InetAddress> addrs = nic.getInetAddresses();
                while (addrs.hasMoreElements()) {
                    InetAddress a = addrs.nextElement();
                    if (a instanceof Inet4Address && !a.isLoopbackAddress()) {
                        ips.add(a.getHostAddress());
                    }
                }
            }
        } catch (Exception ignored) {
        }
        return ips;
    }

    private String generateCode() {
        String chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
        for (int t = 0; t < 40; t++) {
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < 4; i++) sb.append(chars.charAt(rng.nextInt(chars.length())));
            String code = sb.toString();
            if (!rooms.containsKey(code)) return code;
        }
        return String.valueOf(System.currentTimeMillis() % 10000);
    }

    private String sanitizeName(String raw) {
        if (raw == null) return "Player";
        String s = raw.replaceAll("[^\\w\\s-]", "").trim();
        if (s.length() > 16) s = s.substring(0, 16);
        return s.isEmpty() ? "Player" : s;
    }

    private String sanitizeChar(String raw) {
        for (String id : CHARACTER_IDS) if (id.equals(raw)) return id;
        return "sid";
    }

    private void handleMessage(WsClient client, JSONObject msg) throws Exception {
        String type = msg.optString("type", "");
        if ("listRooms".equals(type)) {
            sendJson(client, new JSONObject().put("type", "rooms").put("rooms", getPublicRoomsSummary()));
            return;
        }
        if ("createRoom".equals(type)) {
            leaveRoom(client);
            Room room = createRoom(client, msg.optString("name"), msg.optString("characterId"),
                    msg.optString("mode"), msg.optBoolean("isPublic", true), msg.optBoolean("botFill", true));
            sendJson(client, new JSONObject().put("type", "joined").put("selfId", client.id)
                    .put("role", "player").put("room", room.toJson()));
            return;
        }
        if ("quickPlay".equals(type)) {
            leaveRoom(client);
            String desired = "2v2".equals(msg.optString("mode")) ? "2v2" : "1v1";
            Room found = null;
            for (Room r : rooms.values()) {
                if (r.isPublic && "lobby".equals(r.phase) && r.mode.equals(desired) && r.players.size() < r.maxPlayers) {
                    found = r;
                    break;
                }
            }
            if (found != null) {
                joinExistingRoom(client, found, msg.optString("name"), msg.optString("characterId"));
            } else {
                Room r = createRoom(client, msg.optString("name"), msg.optString("characterId"),
                        desired, true, true);
                sendJson(client, new JSONObject().put("type", "joined").put("selfId", client.id)
                        .put("role", "player").put("room", r.toJson()));
                if (msg.optBoolean("autoStart", false)) startMatch(r);
            }
            return;
        }
        if ("joinRoom".equals(type)) {
            String code = msg.optString("code", "").toUpperCase(Locale.US).trim();
            Room r = rooms.get(code);
            if (r == null) {
                sendJson(client, new JSONObject().put("type", "error")
                        .put("message", "Room \"" + code + "\" not found on this Wi-Fi."));
                return;
            }
            leaveRoom(client);
            joinExistingRoom(client, r, msg.optString("name"), msg.optString("characterId"));
            return;
        }
        if ("leaveRoom".equals(type)) {
            leaveRoom(client);
            sendJson(client, new JSONObject().put("type", "left"));
            return;
        }

        if (client.roomCode == null) return;
        Room room = rooms.get(client.roomCode);
        if (room == null) return;
        Player self = room.players.get(client.id);

        synchronized (room) {
            switch (type) {
                case "selectCharacter":
                    if (self == null) return;
                    self.characterId = sanitizeChar(msg.optString("characterId"));
                    broadcastRoom(room, new JSONObject().put("type", "roomState").put("room", room.toJson()), null);
                    break;
                case "switchTeam":
                    if (self == null || !"lobby".equals(room.phase)) return;
                    String target = "red".equals(msg.optString("team")) ? "red" : "blue";
                    int perTeam = "2v2".equals(room.mode) ? 2 : 1;
                    Set<Integer> used = new HashSet<>();
                    for (Player p : room.players.values()) {
                        if (p.team.equals(target) && !p.id.equals(self.id)) used.add(p.slot);
                    }
                    for (int s = 0; s < perTeam; s++) {
                        if (!used.contains(s)) {
                            self.team = target;
                            self.slot = s;
                            broadcastRoom(room, new JSONObject().put("type", "roomState").put("room", room.toJson()), null);
                            break;
                        }
                    }
                    break;
                case "toggleBotFill":
                    if (!room.hostId.equals(client.id) || !"lobby".equals(room.phase)) return;
                    room.botFill = msg.optBoolean("botFill", true);
                    broadcastRoom(room, new JSONObject().put("type", "roomState").put("room", room.toJson()), null);
                    break;
                case "setMode":
                    if (!room.hostId.equals(client.id) || !"lobby".equals(room.phase)) return;
                    room.mode = "2v2".equals(msg.optString("mode")) ? "2v2" : "1v1";
                    room.maxPlayers = "2v2".equals(room.mode) ? 4 : 2;
                    broadcastRoom(room, new JSONObject().put("type", "roomState").put("room", room.toJson()), null);
                    break;
                case "startMatch":
                case "rematch":
                    if (!room.hostId.equals(client.id)) return;
                    startMatch(room);
                    break;
                case "state":
                    if (self == null || !self.alive) return;
                    self.x = clamp(msg.optDouble("x", 0), -MAP_HALF, MAP_HALF);
                    self.y = clamp(msg.optDouble("y", 0), -4, 18);
                    self.z = clamp(msg.optDouble("z", 0), -MAP_HALF, MAP_HALF);
                    self.yaw = msg.optDouble("yaw", 0);
                    self.pitch = msg.optDouble("pitch", 0);
                    self.crouch = msg.optBoolean("crouch", false);
                    self.moving = msg.optBoolean("moving", false);
                    self.anim = msg.optString("anim", "idle");
                    broadcastRoom(room, new JSONObject().put("type", "pState")
                            .put("id", self.id).put("x", self.x).put("y", self.y).put("z", self.z)
                            .put("yaw", self.yaw).put("pitch", self.pitch).put("crouch", self.crouch)
                            .put("moving", self.moving).put("anim", self.anim)
                            .put("hp", Math.round(self.hp)).put("shield", Math.round(self.shield)), client.id);
                    break;
                case "botStates": {
                    if (!room.hostId.equals(client.id)) return;
                    JSONArray arr = msg.optJSONArray("bots");
                    if (arr == null) return;
                    JSONArray outArr = new JSONArray();
                    for (int i = 0; i < arr.length(); i++) {
                        JSONObject b = arr.getJSONObject(i);
                        Player bot = room.bots.get(b.optString("id"));
                        if (bot == null || !bot.alive) continue;
                        bot.x = clamp(b.optDouble("x", 0), -MAP_HALF, MAP_HALF);
                        bot.y = clamp(b.optDouble("y", 0), -4, 18);
                        bot.z = clamp(b.optDouble("z", 0), -MAP_HALF, MAP_HALF);
                        bot.yaw = b.optDouble("yaw", 0);
                        bot.moving = b.optBoolean("moving", false);
                        bot.crouch = b.optBoolean("crouch", false);
                        bot.anim = b.optString("anim", "idle");
                        outArr.put(new JSONObject().put("id", bot.id).put("x", bot.x).put("y", bot.y)
                                .put("z", bot.z).put("yaw", bot.yaw).put("moving", bot.moving)
                                .put("crouch", bot.crouch).put("anim", bot.anim)
                                .put("hp", Math.round(bot.hp)).put("shield", Math.round(bot.shield)));
                    }
                    if (outArr.length() > 0) {
                        broadcastRoom(room, new JSONObject().put("type", "botStates").put("bots", outArr), client.id);
                    }
                    break;
                }
                case "fire": {
                    String aid = msg.optString("actorId");
                    String actorId = (room.hostId.equals(client.id) && room.bots.containsKey(aid)) ? aid : (self != null ? self.id : null);
                    if (actorId == null) return;
                    broadcastRoom(room, new JSONObject().put("type", "fire").put("actorId", actorId)
                            .put("origin", msg.opt("origin")).put("dir", msg.opt("dir"))
                            .put("color", msg.opt("color")).put("weaponType", msg.optString("weaponType", "pulse")), client.id);
                    break;
                }
                case "weaponSwitch": {
                    if (self == null) return;
                    broadcastRoom(room, new JSONObject().put("type", "weaponSwitch")
                            .put("actorId", self.id).put("weaponId", msg.optString("weaponId", "m416")), client.id);
                    break;
                }
                case "grenade": {
                    if (self == null) return;
                    broadcastRoom(room, new JSONObject().put("type", "grenade")
                            .put("actorId", self.id).put("origin", msg.opt("origin")).put("vel", msg.opt("vel")), client.id);
                    break;
                }
                case "hit": {
                    Player targetP = findFighter(room, msg.optString("targetId"));
                    String aid = msg.optString("attackerId");
                    Player attacker = (room.hostId.equals(client.id) && room.bots.containsKey(aid)) ? room.bots.get(aid) : self;
                    if (targetP == null) return;
                    applyDamage(room, targetP, attacker, msg.optDouble("damage", 10),
                            msg.optString("hitKind", "bullet"), msg.optBoolean("headshot", false), msg.optJSONObject("dir"),
                            msg.optDouble("knockback", 0), msg.optDouble("stunSec", 0),
                            msg.optDouble("slowSec", 0), msg.optDouble("empSec", 0),
                            msg.optDouble("revealSec", 0));
                    break;
                }
                case "power": {
                    String aid = msg.optString("actorId");
                    Player actor = (room.hostId.equals(client.id) && room.bots.containsKey(aid)) ? room.bots.get(aid) : self;
                    if (actor == null || !actor.alive) return;
                    actor.shield = Math.min(100, actor.shield + Math.min(45, msg.optDouble("shieldGain", 0)));
                    actor.hp = Math.min(100, actor.hp + Math.min(30, msg.optDouble("healGain", 0)));
                    broadcastRoom(room, new JSONObject().put("type", "power").put("actorId", actor.id)
                            .put("characterId", actor.characterId).put("origin", msg.opt("origin"))
                            .put("dir", msg.opt("dir")).put("hp", Math.round(actor.hp))
                            .put("shield", Math.round(actor.shield)), null);
                    break;
                }
                case "dialogue": {
                    String aid = msg.optString("actorId");
                    Player actor = (room.hostId.equals(client.id) && room.bots.containsKey(aid)) ? room.bots.get(aid) : self;
                    if (actor == null) return;
                    String line = msg.optString("line", "");
                    if (line.length() > 140) line = line.substring(0, 140);
                    broadcastRoom(room, new JSONObject().put("type", "dialogue").put("actorId", actor.id)
                            .put("actorName", actor.name).put("characterId", actor.characterId)
                            .put("team", actor.team).put("line", line), null);
                    break;
                }
                case "emote": {
                    String aid = msg.optString("actorId");
                    Player actor = (room.hostId.equals(client.id) && room.bots.containsKey(aid)) ? room.bots.get(aid) : self;
                    if (actor == null) return;
                    broadcastRoom(room, new JSONObject().put("type", "emote").put("actorId", actor.id)
                            .put("characterId", actor.characterId).put("emoteId", msg.optString("emoteId", "default")), null);
                    break;
                }
                case "pickup": {
                    String aid = msg.optString("actorId");
                    Player actor = (room.hostId.equals(client.id) && room.bots.containsKey(aid)) ? room.bots.get(aid) : self;
                    Pickup pk = room.pickups.get(msg.optString("pickupId"));
                    if (actor == null || !actor.alive || pk == null || !pk.active) return;
                    pk.active = false;
                    pk.respawnAt = System.currentTimeMillis() + 18000;
                    if ("medkit".equals(pk.kind)) actor.hp = Math.min(100, actor.hp + 40);
                    else if ("shield".equals(pk.kind)) actor.shield = Math.min(100, actor.shield + 45);
                    else if ("airdrop".equals(pk.kind)) {
                        actor.hp = Math.min(100, actor.hp + 35);
                        actor.shield = Math.min(100, actor.shield + 50);
                    }
                    broadcastRoom(room, new JSONObject().put("type", "pickupTaken").put("pickupId", pk.id)
                            .put("actorId", actor.id).put("kind", pk.kind)
                            .put("hp", Math.round(actor.hp)).put("shield", Math.round(actor.shield)), null);
                    break;
                }
                case "chat": {
                    String text = msg.optString("text", "").trim();
                    if (text.isEmpty()) return;
                    if (text.length() > 120) text = text.substring(0, 120);
                    broadcastRoom(room, new JSONObject().put("type", "chat")
                            .put("senderName", self != null ? self.name : "Spectator")
                            .put("team", self != null ? self.team : "spectator")
                            .put("text", text), null);
                    break;
                }
            }
        }
    }

    private Room createRoom(WsClient host, String name, String charId, String mode, boolean isPublic, boolean botFill) {
        String code = generateCode();
        String validMode = "2v2".equals(mode) ? "2v2" : "1v1";
        Room room = new Room(code, validMode, isPublic, botFill, host.id);
        room.connections.add(host.id);
        Player p = new Player(host.id, sanitizeName(name), sanitizeChar(charId), "blue", 0, false, true);
        double[] sp = SPAWN_POINTS[0][0];
        p.x = sp[0];
        p.z = sp[1];
        p.yaw = sp[2];
        room.players.put(host.id, p);
        rooms.put(code, room);
        host.roomCode = code;
        return room;
    }

    private void joinExistingRoom(WsClient client, Room room, String rawName, String rawChar) throws Exception {
        synchronized (room) {
            String name = sanitizeName(rawName);
            room.connections.add(client.id);
            client.roomCode = room.code;
            int[] slot = "lobby".equals(room.phase) ? assignTeamSlot(room) : null;
            if (slot != null) {
                String team = slot[0] == 0 ? "blue" : "red";
                Player p = new Player(client.id, name, sanitizeChar(rawChar), team, slot[1], false, false);
                double[] sp = SPAWN_POINTS[slot[0]][slot[1]];
                p.x = sp[0];
                p.z = sp[1];
                p.yaw = sp[2];
                room.players.put(client.id, p);
                sendJson(client, new JSONObject().put("type", "joined").put("selfId", client.id)
                        .put("role", "player").put("room", room.toJson()));
                broadcastRoom(room, new JSONObject().put("type", "roomState").put("room", room.toJson()), client.id);
                broadcastRoom(room, new JSONObject().put("type", "system").put("text", name + " entered the house!"), null);
            } else {
                room.spectators.add(client.id);
                sendJson(client, new JSONObject().put("type", "joined").put("selfId", client.id)
                        .put("role", "spectator").put("room", room.toJson()));
            }
        }
    }

    private int[] assignTeamSlot(Room room) {
        int perTeam = "2v2".equals(room.mode) ? 2 : 1;
        int blue = 0, red = 0;
        Set<String> used = new HashSet<>();
        for (Player p : room.players.values()) {
            if ("blue".equals(p.team)) blue++;
            else red++;
            used.add(p.team + ":" + p.slot);
        }
        if (blue + red >= room.maxPlayers) return null;
        int first = blue <= red ? 0 : 1;
        for (int s = 0; s < perTeam; s++) {
            String t = first == 0 ? "blue" : "red";
            if (!used.contains(t + ":" + s)) return new int[]{first, s};
        }
        int alt = 1 - first;
        for (int s = 0; s < perTeam; s++) {
            String t = alt == 0 ? "blue" : "red";
            if (!used.contains(t + ":" + s)) return new int[]{alt, s};
        }
        return null;
    }

    private void leaveRoom(WsClient client) {
        String code = client.roomCode;
        if (code == null) return;
        client.roomCode = null;
        Room room = rooms.get(code);
        if (room == null) return;
        synchronized (room) {
            room.connections.remove(client.id);
            room.spectators.remove(client.id);
            room.players.remove(client.id);
            if (room.players.isEmpty() && room.spectators.isEmpty()) {
                rooms.remove(code);
                return;
            }
            if (room.hostId.equals(client.id)) {
                Player next = room.players.values().stream().findFirst().orElse(null);
                if (next != null) {
                    room.hostId = next.id;
                    for (Player p : room.players.values()) p.isHost = p.id.equals(room.hostId);
                }
            }
            try {
                broadcastRoom(room, new JSONObject().put("type", "roomState").put("room", room.toJson()), null);
            } catch (Exception ignored) {
            }
            if ("playing".equals(room.phase)) checkRoundOutcome(room);
        }
    }

    private void startMatch(Room room) throws Exception {
        room.blueScore = 0;
        room.redScore = 0;
        room.round = 1;
        room.matchWinner = null;
        for (Player p : room.players.values()) {
            p.kills = 0;
            p.deaths = 0;
            p.damageDealt = 0;
        }
        room.bots.clear();
        if (room.botFill) {
            int perTeam = "2v2".equals(room.mode) ? 2 : 1;
            Set<String> usedChars = new HashSet<>();
            for (Player p : room.players.values()) usedChars.add(p.characterId);
            int idx = 0;
            for (int tIdx = 0; tIdx < 2; tIdx++) {
                String team = tIdx == 0 ? "blue" : "red";
                Set<Integer> usedSlots = new HashSet<>();
                for (Player p : room.players.values()) if (p.team.equals(team)) usedSlots.add(p.slot);
                for (int s = 0; s < perTeam; s++) {
                    if (usedSlots.contains(s)) continue;
                    String ch = CHARACTER_IDS[idx % CHARACTER_IDS.length];
                    for (int k = 0; k < CHARACTER_IDS.length; k++) {
                        String cand = CHARACTER_IDS[(idx + k) % CHARACTER_IDS.length];
                        if (!usedChars.contains(cand)) {
                            ch = cand;
                            usedChars.add(cand);
                            idx += k + 1;
                            break;
                        }
                    }
                    String bid = "bot_" + team + "_" + s;
                    Player bot = new Player(bid, BOT_NAMES.get(ch), ch, team, s, true, false);
                    room.bots.put(bid, bot);
                }
            }
        }
        startRound(room);
    }

    private void startRound(Room room) throws Exception {
        room.roundWinner = null;
        room.phase = "countdown";
        room.phaseTimer = 3.2;
        for (Player f : room.allFighters()) {
            int tIdx = "blue".equals(f.team) ? 0 : 1;
            double[] sp = SPAWN_POINTS[tIdx][Math.min(f.slot, 1)];
            f.x = sp[0];
            f.y = 0;
            f.z = sp[1];
            f.yaw = sp[2];
            f.pitch = 0;
            f.hp = 100;
            f.shield = 35;
            f.alive = true;
            f.crouch = false;
            f.moving = false;
            f.anim = "idle";
        }
        room.pickups.clear();
        for (int i = 0; i < PICKUP_SPOTS.length; i++) {
            String pid = "pk_" + (i + 1);
            room.pickups.put(pid, new Pickup(pid, (Double) PICKUP_SPOTS[i][0], (Double) PICKUP_SPOTS[i][1], (String) PICKUP_SPOTS[i][2]));
        }
        room.resetZone(rng);
        broadcastRoom(room, new JSONObject().put("type", "roundStart").put("room", room.toJson()), null);
    }

    private Player findFighter(Room room, String id) {
        Player p = room.players.get(id);
        return p != null ? p : room.bots.get(id);
    }

    private void applyDamage(Room room, Player target, Player attacker, double rawDmg, String hitKind, boolean headshot,
                             JSONObject dir, double knockback, double stunSec, double slowSec,
                             double empSec, double revealSec) throws Exception {
        if (!"playing".equals(room.phase) || !target.alive) return;
        double dmg = Math.max(1, Math.min(85, rawDmg));
        if (attacker != null && !attacker.id.equals(target.id) && attacker.team.equals(target.team) && !"zone".equals(hitKind)) {
            return;
        }
        double rem = dmg;
        if (target.shield > 0 && !"zone".equals(hitKind)) {
            double absorb = Math.min(target.shield, rem * 0.65);
            target.shield = Math.max(0, target.shield - absorb);
            rem -= absorb;
        }
        target.hp = Math.max(0, target.hp - rem);
        if (attacker != null && !attacker.id.equals(target.id)) attacker.damageDealt += dmg;
        boolean ko = target.hp <= 0;
        if (ko) {
            target.alive = false;
            target.deaths++;
            target.anim = "ko";
            if (attacker != null && !attacker.id.equals(target.id)) attacker.kills++;
        }
        JSONObject ev = new JSONObject().put("type", "damaged").put("targetId", target.id)
                .put("attackerId", attacker != null ? attacker.id : JSONObject.NULL)
                .put("attackerName", attacker != null ? attacker.name : "EVICTION ZONE")
                .put("targetName", target.name).put("damage", Math.round(dmg))
                .put("hp", Math.round(target.hp)).put("shield", Math.round(target.shield))
                .put("hitKind", hitKind).put("headshot", headshot).put("knockback", knockback)
                .put("stunSec", stunSec).put("slowSec", slowSec).put("empSec", empSec)
                .put("revealSec", revealSec).put("ko", ko);
        if (dir != null) ev.put("dir", dir);
        broadcastRoom(room, ev, null);

        if (ko) {
            broadcastRoom(room, new JSONObject().put("type", "ko")
                    .put("targetId", target.id).put("targetName", target.name).put("targetTeam", target.team)
                    .put("attackerId", attacker != null ? attacker.id : JSONObject.NULL)
                    .put("attackerName", attacker != null ? attacker.name : "EVICTION ZONE")
                    .put("attackerTeam", attacker != null ? attacker.team : JSONObject.NULL)
                    .put("hitKind", hitKind).put("headshot", headshot), null);
            checkRoundOutcome(room);
        }
    }

    private void checkRoundOutcome(Room room) {
        try {
            if (!"playing".equals(room.phase)) return;
            int blueAlive = 0, redAlive = 0, blueTotal = 0, redTotal = 0;
            for (Player f : room.allFighters()) {
                if ("blue".equals(f.team)) {
                    blueTotal++;
                    if (f.alive) blueAlive++;
                } else {
                    redTotal++;
                    if (f.alive) redAlive++;
                }
            }
            if (blueTotal == 0 || redTotal == 0) return;
            if (blueAlive == 0 || redAlive == 0) {
                String winner = blueAlive > redAlive ? "blue" : redAlive > blueAlive ? "red" : "draw";
                room.roundWinner = winner;
                if ("blue".equals(winner)) room.blueScore++;
                else if ("red".equals(winner)) room.redScore++;

                JSONObject scores = new JSONObject().put("blue", room.blueScore).put("red", room.redScore);
                if (room.blueScore >= TARGET_ROUNDS || room.redScore >= TARGET_ROUNDS) {
                    room.matchWinner = room.blueScore >= TARGET_ROUNDS ? "blue" : "red";
                    room.phase = "matchOver";
                    broadcastRoom(room, new JSONObject().put("type", "matchOver").put("winner", room.matchWinner)
                            .put("scores", scores).put("room", room.toJson()), null);
                } else {
                    room.phase = "roundOver";
                    room.phaseTimer = 3.8;
                    broadcastRoom(room, new JSONObject().put("type", "roundOver").put("winner", winner)
                            .put("round", room.round).put("scores", scores).put("room", room.toJson()), null);
                }
            }
        } catch (Exception ignored) {
        }
    }

    private void tickRooms() {
        int tick = tickCount.incrementAndGet();
        double dt = 0.1;
        long now = System.currentTimeMillis();
        for (Room room : new ArrayList<>(rooms.values())) {
            synchronized (room) {
                try {
                    if ("countdown".equals(room.phase)) {
                        room.phaseTimer -= dt;
                        if (room.phaseTimer <= 0) {
                            room.phase = "playing";
                            room.phaseTimer = 0;
                            broadcastRoom(room, new JSONObject().put("type", "phaseChange")
                                    .put("phase", "playing").put("round", room.round).put("zone", room.zoneJson()), null);
                        }
                        continue;
                    }
                    if ("roundOver".equals(room.phase)) {
                        room.phaseTimer -= dt;
                        if (room.phaseTimer <= 0) {
                            room.round++;
                            startRound(room);
                        }
                        continue;
                    }
                    if (!"playing".equals(room.phase)) continue;

                    if (!room.zoneShrinking) {
                        room.zoneTimer -= dt;
                        if (room.zoneTimer <= 0) {
                            room.zoneShrinking = true;
                            room.zoneTimer = 14;
                        }
                    } else {
                        double speed = 2.6 + room.zoneStage * 0.6;
                        double distR = room.zoneRadius - room.zoneTargetRadius;
                        if (distR > 0.2) {
                            double step = Math.min(distR, speed * dt);
                            double t = step / distR;
                            room.zoneRadius -= step;
                            room.zoneX += (room.zoneTargetX - room.zoneX) * t;
                            room.zoneZ += (room.zoneTargetZ - room.zoneZ) * t;
                        } else {
                            room.zoneShrinking = false;
                            room.zoneStage++;
                            room.zoneTimer = 10;
                            room.zoneTargetRadius = Math.max(8, room.zoneTargetRadius * 0.56);
                            room.zoneTargetX = room.zoneX + (rng.nextDouble() - 0.5) * Math.max(4, room.zoneRadius * 0.28);
                            room.zoneTargetZ = room.zoneZ + (rng.nextDouble() - 0.5) * Math.max(4, room.zoneRadius * 0.28);
                            room.zoneDps = Math.min(12, 1.5 + room.zoneStage * 1.4);
                        }
                    }

                    if (tick % 10 == 0) {
                        for (Player f : room.allFighters()) {
                            if (!f.alive) continue;
                            if (Math.hypot(f.x - room.zoneX, f.z - room.zoneZ) > room.zoneRadius) {
                                applyDamage(room, f, null, room.zoneDps, "zone", false, null, 0, 0, 0, 0, 0);
                            }
                        }
                        JSONArray respawned = new JSONArray();
                        for (Pickup pk : room.pickups.values()) {
                            if (!pk.active && now >= pk.respawnAt) {
                                pk.active = true;
                                respawned.put(pk.toJson());
                            }
                        }
                        if (respawned.length() > 0) {
                            broadcastRoom(room, new JSONObject().put("type", "pickupsRespawn").put("pickups", respawned), null);
                        }
                    }
                    if (tick % 5 == 0) {
                        broadcastRoom(room, new JSONObject().put("type", "zoneUpdate").put("zone", room.zoneJson()), null);
                    }
                } catch (Exception ignored) {
                }
            }
        }
    }

    private JSONArray getPublicRoomsSummary() {
        JSONArray arr = new JSONArray();
        for (Room r : rooms.values()) {
            if (!r.isPublic) continue;
            try {
                Player host = r.players.get(r.hostId);
                arr.put(new JSONObject().put("code", r.code)
                        .put("hostName", host != null ? host.name : "Host")
                        .put("mode", r.mode).put("humanCount", r.players.size())
                        .put("maxPlayers", r.maxPlayers).put("phase", r.phase)
                        .put("scores", new JSONObject().put("blue", r.blueScore).put("red", r.redScore))
                        .put("botFill", r.botFill).put("spectatorCount", r.spectators.size())
                        .put("createdAt", r.createdAt));
            } catch (Exception ignored) {
            }
        }
        return arr;
    }

    private static double clamp(double v, double lo, double hi) {
        return Math.max(lo, Math.min(hi, v));
    }

    private static class WsClient {
        final String id;
        final Socket socket;
        final OutputStream out;
        volatile String roomCode = null;
        volatile boolean closed = false;

        WsClient(String id, Socket socket, OutputStream out) {
            this.id = id;
            this.socket = socket;
            this.out = out;
        }
    }

    private static class Pickup {
        final String id, kind;
        final double x, z;
        boolean active = true;
        long respawnAt = 0;

        Pickup(String id, double x, double z, String kind) {
            this.id = id;
            this.x = x;
            this.z = z;
            this.kind = kind;
        }

        JSONObject toJson() throws Exception {
            return new JSONObject().put("id", id).put("x", x).put("z", z).put("kind", kind).put("active", active);
        }
    }

    private static class Player {
        final String id;
        String name, characterId, team, anim = "idle";
        int slot, kills = 0, deaths = 0;
        boolean isBot, isHost, ready = true, alive = true, crouch = false, moving = false;
        double hp = 100, shield = 35, damageDealt = 0, x = 0, y = 0, z = 0, yaw = 0, pitch = 0;

        Player(String id, String name, String characterId, String team, int slot, boolean isBot, boolean isHost) {
            this.id = id;
            this.name = name;
            this.characterId = characterId;
            this.team = team;
            this.slot = slot;
            this.isBot = isBot;
            this.isHost = isHost;
        }

        JSONObject toJson() throws Exception {
            return new JSONObject().put("id", id).put("name", name).put("characterId", characterId)
                    .put("team", team).put("slot", slot).put("ready", ready).put("isBot", isBot)
                    .put("isHost", isHost).put("alive", alive).put("hp", Math.round(hp))
                    .put("maxHp", 100).put("shield", Math.round(shield)).put("maxShield", 100)
                    .put("kills", kills).put("deaths", deaths).put("damageDealt", Math.round(damageDealt))
                    .put("x", x).put("y", y).put("z", z).put("yaw", yaw).put("pitch", pitch)
                    .put("crouch", crouch).put("moving", moving).put("anim", anim);
        }
    }

    private static class Room {
        final String code;
        String mode;
        int maxPlayers;
        boolean isPublic, botFill;
        String hostId, phase = "lobby", roundWinner = null, matchWinner = null;
        double phaseTimer = 0;
        int round = 1, blueScore = 0, redScore = 0;
        final long createdAt = System.currentTimeMillis();
        final Set<String> connections = Collections.synchronizedSet(new HashSet<>());
        final Set<String> spectators = Collections.synchronizedSet(new HashSet<>());
        final Map<String, Player> players = new HashMap<>();
        final Map<String, Player> bots = new HashMap<>();
        final Map<String, Pickup> pickups = new HashMap<>();

        double zoneX = 0, zoneZ = 0, zoneRadius = 82, zoneTargetX = 0, zoneTargetZ = 0, zoneTargetRadius = 46;
        double zoneTimer = 16, zoneDps = 1.5;
        int zoneStage = 1;
        boolean zoneShrinking = false;

        Room(String code, String mode, boolean isPublic, boolean botFill, String hostId) {
            this.code = code;
            this.mode = mode;
            this.maxPlayers = "2v2".equals(mode) ? 4 : 2;
            this.isPublic = isPublic;
            this.botFill = botFill;
            this.hostId = hostId;
        }

        void resetZone(Random rng) {
            zoneX = 0;
            zoneZ = 0;
            zoneRadius = 82;
            zoneTargetX = (rng.nextDouble() - 0.5) * 24;
            zoneTargetZ = (rng.nextDouble() - 0.5) * 24;
            zoneTargetRadius = 46;
            zoneStage = 1;
            zoneTimer = 16;
            zoneShrinking = false;
            zoneDps = 1.5;
        }

        List<Player> allFighters() {
            List<Player> list = new ArrayList<>(players.values());
            list.addAll(bots.values());
            return list;
        }

        JSONObject zoneJson() throws Exception {
            return new JSONObject().put("x", zoneX).put("z", zoneZ).put("radius", zoneRadius)
                    .put("targetX", zoneTargetX).put("targetZ", zoneTargetZ)
                    .put("targetRadius", zoneTargetRadius).put("stage", zoneStage)
                    .put("timer", zoneTimer).put("shrinking", zoneShrinking).put("dps", zoneDps);
        }

        JSONObject toJson() throws Exception {
            JSONArray pArr = new JSONArray();
            for (Player p : allFighters()) pArr.put(p.toJson());
            JSONArray pkArr = new JSONArray();
            for (Pickup pk : pickups.values()) pkArr.put(pk.toJson());
            return new JSONObject().put("code", code).put("mode", mode).put("maxPlayers", maxPlayers)
                    .put("isPublic", isPublic).put("botFill", botFill).put("hostId", hostId)
                    .put("phase", phase).put("phaseTimer", phaseTimer).put("round", round)
                    .put("scores", new JSONObject().put("blue", blueScore).put("red", redScore))
                    .put("targetRounds", TARGET_ROUNDS)
                    .put("roundWinner", roundWinner != null ? roundWinner : JSONObject.NULL)
                    .put("matchWinner", matchWinner != null ? matchWinner : JSONObject.NULL)
                    .put("spectatorCount", spectators.size()).put("players", pArr)
                    .put("pickups", pkArr).put("zone", zoneJson());
        }
    }
}
