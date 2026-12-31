const std = @import("std");

const Acc = struct {
    errors: i64 = 0,
    bytes: i64 = 0,
    lats: std.ArrayList(i64) = .empty,
};

const Row = struct {
    service: []const u8,
    count: i64,
    errors: i64,
    bytes: i64,
    min_ms: i64,
    avg_ms: i64,
    p95_ms: i64,
    max_ms: i64,
};

fn parseU64(s: []const u8) ?i64 {
    if (s.len == 0) return null;
    var v: i64 = 0;
    for (s) |c| {
        if (c < '0' or c > '9') return null;
        v = v * 10 + @as(i64, c - '0');
    }
    return v;
}

fn rowLess(_: void, a: Row, b: Row) bool {
    if (a.errors != b.errors) return a.errors > b.errors;
    if (a.p95_ms != b.p95_ms) return a.p95_ms > b.p95_ms;
    return std.mem.order(u8, a.service, b.service) == .lt;
}

fn appendJsonStr(out: *std.ArrayList(u8), alloc: std.mem.Allocator, s: []const u8) !void {
    try out.append(alloc, '"');
    var hex: [6]u8 = undefined;
    for (s) |c| {
        switch (c) {
            '"' => try out.appendSlice(alloc, "\\\""),
            '\\' => try out.appendSlice(alloc, "\\\\"),
            0x08 => try out.appendSlice(alloc, "\\b"),
            0x0c => try out.appendSlice(alloc, "\\f"),
            '\n' => try out.appendSlice(alloc, "\\n"),
            '\r' => try out.appendSlice(alloc, "\\r"),
            '\t' => try out.appendSlice(alloc, "\\t"),
            0x00...0x07, 0x0b, 0x0e...0x1f => {
                try out.appendSlice(alloc, try std.fmt.bufPrint(&hex, "\\u{x:0>4}", .{c}));
            },
            else => try out.append(alloc, c),
        }
    }
    try out.append(alloc, '"');
}

pub fn main() !void {
    const alloc = std.heap.smp_allocator;
    const io = std.Io.Threaded.global_single_threaded.io();

    var input: std.ArrayList(u8) = .empty;
    defer input.deinit(alloc);
    var chunk: [4096]u8 = undefined;
    const stdin_file = std.Io.File.stdin();
    while (true) {
        const n = stdin_file.readStreaming(io, &.{&chunk}) catch |err| switch (err) {
            error.EndOfStream => break,
            else => return err,
        };
        if (n == 0) break;
        try input.appendSlice(alloc, chunk[0..n]);
    }

    var groups = std.StringHashMap(Acc).init(alloc);
    defer groups.deinit();

    var header_seen = false;
    var matched: i64 = 0;
    var filtered: i64 = 0;
    var malformed: i64 = 0;

    var lines = std.mem.splitScalar(u8, input.items, '\n');
    while (lines.next()) |raw| {
        const line = std.mem.trim(u8, raw, " \t\r\n");
        if (line.len == 0 or line[0] == '#') continue;
        if (!header_seen and std.mem.eql(u8, line, "ts,env,service,path,status,latency_ms,bytes")) {
            header_seen = true;
            continue;
        }
        var parts: [8][]const u8 = undefined;
        var nf: usize = 0;
        var it = std.mem.splitScalar(u8, line, ',');
        while (it.next()) |part| {
            if (nf < 8) parts[nf] = part;
            nf += 1;
        }
        if (nf != 7) {
            malformed += 1;
            continue;
        }
        const ts = parseU64(parts[0]);
        const status = parseU64(parts[4]);
        const lat = parseU64(parts[5]);
        const nbytes = parseU64(parts[6]);
        if (ts == null or parts[1].len == 0 or parts[2].len == 0 or parts[3].len == 0 or
            status == null or status.? < 100 or status.? > 599 or lat == null or nbytes == null)
        {
            malformed += 1;
            continue;
        }
        if (!std.mem.eql(u8, parts[1], "prod") or std.mem.eql(u8, parts[3], "/health")) {
            filtered += 1;
            continue;
        }
        matched += 1;
        const gop = try groups.getOrPut(parts[2]);
        if (!gop.found_existing) gop.value_ptr.* = .{};
        if (status.? >= 500) gop.value_ptr.errors += 1;
        gop.value_ptr.bytes += nbytes.?;
        try gop.value_ptr.lats.append(alloc, lat.?);
    }

    var rows: std.ArrayList(Row) = .empty;
    defer rows.deinit(alloc);
    var git = groups.iterator();
    while (git.next()) |entry| {
        const lats = entry.value_ptr.lats.items;
        std.mem.sort(i64, lats, {}, comptime std.sort.asc(i64));
        const cnt: i64 = @intCast(lats.len);
        var sum: i64 = 0;
        for (lats) |v| sum += v;
        const idx: usize = @intCast(@min(cnt - 1, @max(0, @divTrunc(95 * cnt + 99, 100) - 1)));
        try rows.append(alloc, .{
            .service = entry.key_ptr.*,
            .count = cnt,
            .errors = entry.value_ptr.errors,
            .bytes = entry.value_ptr.bytes,
            .min_ms = lats[0],
            .avg_ms = @divTrunc(sum, cnt),
            .p95_ms = lats[idx],
            .max_ms = lats[lats.len - 1],
        });
    }
    std.mem.sort(Row, rows.items, {}, rowLess);

    var out: std.ArrayList(u8) = .empty;
    defer out.deinit(alloc);
    var tmp: [512]u8 = undefined;
    try out.appendSlice(alloc, try std.fmt.bufPrint(
        &tmp,
        "RESULT={{\"matched\":{d},\"filtered\":{d},\"malformed\":{d},\"services\":[",
        .{ matched, filtered, malformed },
    ));
    for (rows.items, 0..) |r, i| {
        if (i > 0) try out.append(alloc, ',');
        try out.appendSlice(alloc, "{\"service\":");
        try appendJsonStr(&out, alloc, r.service);
        try out.appendSlice(alloc, try std.fmt.bufPrint(
            &tmp,
            ",\"count\":{d},\"errors\":{d},\"bytes\":{d}," ++
                "\"min_ms\":{d},\"avg_ms\":{d},\"p95_ms\":{d},\"max_ms\":{d}}}",
            .{ r.count, r.errors, r.bytes, r.min_ms, r.avg_ms, r.p95_ms, r.max_ms },
        ));
    }
    try out.appendSlice(alloc, "]}\n");
    try std.Io.File.stdout().writeStreamingAll(io, out.items);
}
