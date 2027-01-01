const std = @import("std");

pub const Problem = struct {
    at: usize,
    what: []const u8,
};

pub const Tree = struct {
    at: usize,
    is: union(enum) {
        int: i64,
        float: f64,
        text: []const u8,
        name: []const u8,
        list: []const Tree,
    },

    pub fn format(tree: Tree, w: *std.Io.Writer) std.Io.Writer.Error!void {
        switch (tree.is) {
            .name => |name| try w.writeAll(name),
            .list => |items| {
                try w.writeByte('(');
                for (items, 0..) |item, i| {
                    if (i > 0) try w.writeByte(' ');
                    try item.format(w);
                }
                try w.writeByte(')');
            },
            .int => |value| try w.print("{d}", .{value}),
            .float => |value| {
                const abs = @abs(value);
                if (abs >= 1e15 or (abs != 0 and abs <= 1e-5)) {
                    try w.print("{e}", .{value});
                } else if (@trunc(value) == value) {
                    try w.print("{d:.1}", .{value});
                } else {
                    try w.print("{d}", .{value});
                }
            },
            .text => |value| {
                try w.writeByte('"');
                for (value) |c| {
                    switch (c) {
                        '\n' => try w.writeAll("\\n"),
                        '\r' => try w.writeAll("\\r"),
                        '\t' => try w.writeAll("\\t"),
                        '\\' => try w.writeAll("\\\\"),
                        '"' => try w.writeAll("\\\""),
                        0...8, 11, 12, 14...31, 127 => try w.print("\\x{x:0>2}", .{c}),
                        else => try w.writeByte(c),
                    }
                }
                try w.writeByte('"');
            },
        }
    }
};

fn endsWord(c: u8) bool {
    if (c <= 32 or  std.mem.findScalar(u8, "()[]{}\n\"';,`", c) != null) {
        return true;
    } else {
        return false;
    }
}

pub const Parser = struct {
    arena: std.mem.Allocator,
    text: []const u8,
    pos: usize = 0,
    problem: Problem = .{ .at = 0, .what = "" },

    pub const Error = error{ Syntax, OutOfMemory };

    fn fail(p: *Parser, at: usize, what: []const u8) Error {
        p.problem = .{ .at = at, .what = what };
        return error.Syntax;
    }

    fn skipBlanks(p: *Parser) void {
        while (p.pos < p.text.len) {
            if (p.text[p.pos] == ';') {
                while (p.pos < p.text.len and p.text[p.pos] != '\n') {
                    p.pos += 1;
                }
            } else if (p.text[p.pos] <= 32) {
                p.pos += 1;
            } else {
                break;
            }
        }
    }

    pub fn next(p: *Parser) Error!?Tree {
        p.skipBlanks();
        if (p.pos == p.text.len) return null;
        return try p.tree();
    }

    fn tree(p: *Parser) Error!Tree {
        switch (p.text[p.pos]) {
            '(', ')', '\'', '[', ']', '{', '}', '`', ',' => {
                return p.fail(p.pos, "not supported yet");
            },
            '"' => return p.string(),
            else => return p.atom(),
        }
    }

    fn string(p: *Parser) Error!Tree {
        const string_start = p.pos;
        p.pos += 1;

        var value: std.ArrayList(u8) = .empty;
        while (p.pos < p.text.len) {
            const c = p.text[p.pos];
            p.pos += 1;
            switch (c) {
                '"' => {
                    return .{.at = string_start, .is = .{ .text = try value.toOwnedSlice(p.arena)}};
                },
                '\\' => {
                    const escaped_at = p.pos - 1;
                    if (p.pos == p.text.len) {
                        return p.fail(escaped_at, "incomplete escape sequence");
                    }

                    const escaped = p.text[p.pos];
                    p.pos += 1;

                    const decoded = switch (escaped) {
                        'n' => '\n',
                        'r' => '\r',
                        't' => '\t',
                        '\\' => '\\',
                        '"' => '"',
                        'x' => blk: {
                            if (p.text.len - p.pos < 2) {
                                return p.fail(escaped_at, "incompelte hex escape");
                            }

                            const byte = std.fmt.parseInt(
                                u8,
                                p.text[p.pos..p.pos + 2],
                                16,
                            ) catch {
                                return p.fail(escaped_at, "incompelte hex escape");
                            };

                            if (!std.ascii.isHex(p.text[p.pos]) or
                                !std.ascii.isHex(p.text[p.pos + 1]))
                            {
                                return p.fail(escaped_at, "incompelte hex escape");
                            }

                            p.pos += 2;
                            break :blk byte;
                        },
                        else => return p.fail(escaped_at, "invalid escaped sequence"),
                    };

                    try value.append(p.arena, decoded);
                },
                else => {
                    try value.append(p.arena, c);
                },
            }
        }

        return p.fail(string_start, "this string is never closed");
    }

    fn atom(p: *Parser) Error!Tree {
        const at = p.pos;
        while (p.pos < p.text.len) {
            const c = p.text[p.pos];
            if (endsWord(c)) {
                break;
            } else {
                p.pos += 1;
            }
        }

        std.debug.assert(p.pos > at);
        const word = p.text[at..p.pos];

        // 1. check if it could be a number with sign
        const signed = word[0] == '+' or word[0] == '-';
        const rest = if (signed) word[1..] else word;

        // 2. check if it is only the sign (a name) or it doesn't start with a digit (e.g -a)
        if (rest.len == 0 or !std.ascii.isDigit(rest[0])) {
            return .{ .at = at, .is = .{ .name = word } };
        }

        // 3. check if it is a number in hex notation 0x...
        const hex = std.ascii.startsWithIgnoreCase(rest, "0x");

        // 4. check if it is a decimal number or an exponential one
        if (!hex and std.mem.findAny(u8, rest, ".eE") != null) {
            const value = std.fmt.parseFloat(f64, word) catch {
                return p.fail(at, "not a number");
            };
            if (!std.math.isFinite(value)) return p.fail(at, "too large for f64");
            return .{ .at = at, .is = .{ .float = value } };
        }

        // 5. here we have a word that started with a digit (2.)
        const value = std.fmt.parseInt(i64, word, 0) catch |err| {
            return p.fail(at, switch (err) {
                error.InvalidCharacter => "not a number",
                error.Overflow => "too large for i64",
            });
        };
        return .{ .at = at, .is = .{ .int = value } };
    }
};

fn place(source: []const u8, at: usize) struct { usize, usize } {
    var line: usize = 1;
    var column: usize = 1;

    for (source[0..at]) |c| {
        if (c == '\n') {
            line += 1;
            column = 1;
        } else if (c & 0xc0 != 0x80) {
            column += 1;
        }
    }

    return .{ line, column };
}

test "parse tree" {
    const tree: Tree = .{ .at = 0, .is = .{ .list = &.{
        .{ .at = 1, .is = .{ .name = "a" } },
        .{ .at = 3, .is = .{ .int = 1 } },
    } } };

    try std.testing.expectEqual(2, tree.is.list.len);
    try std.testing.expectEqualStrings("a", tree.is.list[0].is.name);

    const other_tree: Tree = .{ .at = 0, .is = .{ .list = &.{
        .{ .at = 1, .is = .{ .name = "+" } },
        .{ .at = 3, .is = .{ .int = 1 } },
        .{ .at = 5, .is = .{ .int = 2 } },
    } } };

    try std.testing.expectEqual(3, other_tree.is.list.len);
    try std.testing.expectEqualStrings("+", other_tree.is.list[0].is.name);
    try std.testing.expectEqual(5, other_tree.is.list[2].at);
}

test "format tree" {
    const name_a: Tree = .{ .at = 0, .is = .{ .name = "a" } };
    try std.testing.expectFmt("a", "{f}", .{name_a});

    const integer: Tree = .{ .at = 0, .is = .{ .int = -7 } };
    try std.testing.expectFmt("-7", "{f}", .{integer});

    const decimal_1: Tree = .{ .at = 0, .is = .{ .float = 2.0 } };
    try std.testing.expectFmt("2.0", "{f}", .{decimal_1});

    const decimal_2: Tree = .{ .at = 0, .is = .{ .float = 2.5 } };
    try std.testing.expectFmt("2.5", "{f}", .{decimal_2});

    const exp_1: Tree = .{ .at = 0, .is = .{ .float = 1e-7 } };
    try std.testing.expectFmt("1e-7", "{f}", .{exp_1});

    const exp_2: Tree = .{ .at = 0, .is = .{ .float = 1e300 } };
    try std.testing.expectFmt("1e300", "{f}", .{exp_2});

    const void_list: Tree = .{ .at = 0, .is = .{ .list = &.{} } };
    try std.testing.expectFmt("()", "{f}", .{void_list});

    const simple_list: Tree = .{ .at = 0, .is = .{ .list = &.{
        .{ .at = 1, .is = .{ .name = "+" } },
        .{ .at = 3, .is = .{ .int = 1 } },
        .{ .at = 5, .is = .{ .int = 2 } },
    } } };
    try std.testing.expectFmt("(+ 1 2)", "{f}", .{simple_list});

    const escaped_text: Tree = .{ .at = 0, .is = .{ .text = "a\"\n" } };
    try std.testing.expectFmt("\"a\\\"\\n\"", "{f}", .{escaped_text});
}

test "places" {
    const text_1 = "abc";
    const text_2 = "ab\ncd";
    const text_3 = "ab\n\nc";
    const text_4 = "è x";

    try std.testing.expectEqual(.{ 1, 1 }, place(text_1, 0));
    try std.testing.expectEqual(.{ 2, 1 }, place(text_2, 3));
    try std.testing.expectEqual(.{ 2, 2 }, place(text_2, 4));
    try std.testing.expectEqual(.{ 3, 1 }, place(text_3, 4));
    try std.testing.expectEqual(.{ 1, 3 }, place(text_4, 3));
}

test "skipBlanks" {
    const cases: []const struct { []const u8, usize } = &.{
        .{ "x", 0 },
        .{ "  x", 2 },
        .{ "\t \nx", 3 },
        .{ "; ciao\nx", 7 },
        .{ ";a\n ;b\nx", 7 },
        .{ ";a", 2 },
    };

    for (cases) |case| {
        const text, const pos = case;
        var p: Parser = .{ .arena = std.testing.allocator, .text = text };
        p.skipBlanks();
        try std.testing.expectEqual(pos, p.pos);
    }
}

fn reread(p: *Parser) ![]const u8 {
    var out: std.Io.Writer.Allocating = .init(p.arena);
    while (try p.next()) |tree| {
        if (out.written().len > 0) try out.writer.writeByte(' ');
        try out.writer.print("{f}", .{tree});
    }
    return out.written();
}

fn expect(text: []const u8, expected: []const u8) !void {
    var arena: std.heap.ArenaAllocator = .init(std.testing.allocator);
    defer arena.deinit();

    var p: Parser = .{
        .arena = arena.allocator(),
        .text = text,
    };

    const result = reread(&p) catch |err| found: {
        if (err != error.Syntax) return err;
        const line, const column = place(p.text, p.problem.at);
        break :found try std.fmt.allocPrint(
            p.arena,
            "{d}:{d} {s}",
            .{line, column, p.problem.what}
        );
    };

    try std.testing.expectEqualStrings(expected, result);
}

test "parse atom" {
    const cases: []const struct { []const u8, []const u8, usize } = &.{
        .{ "ciao mondo", "ciao", 4 },
    };
    for (cases) |case| {
        const text, const name, const pos = case;
        var p: Parser = .{ .arena = std.testing.allocator, .text = text };
        const next = (try p.next()).?;
        try std.testing.expectEqualStrings(name, next.is.name);
        try std.testing.expectEqual(pos, p.pos);
    }
}

test "reread" {
    const cases = [_]struct { []const u8, []const u8 }{
        .{ "ciao mondo", "ciao mondo" },
        .{ "- -> b.vx empty? .5", "- -> b.vx empty? .5" },
        .{ "perché", "perché" },
        .{ "uno;commento\ndue", "uno due" },
        .{ "- + -x", "- + -x" },
        .{ "ok 12abc", "1:4 not a number" },
        .{ "0 -7 +7 007", "0 -7 7 7" },
        .{ "0xfe -0x10 0x1e3", "254 -16 483" },
        .{ "1_000", "1000" },
        .{ "-9223372036854775808", "-9223372036854775808" },
        .{ "9223372036854775808", "1:1 too large for i64" },
        .{ "2.0 -0.5 1e3", "2.0 -0.5 1000.0" },
        .{ "1.2.3", "1:1 not a number" },
        .{ "1e999", "1:1 too large for f64" },
        .{ "12\n7", "12 7" },
    };
    var i: usize = 0;
    while (i < cases.len) {
        try expect(cases[i].@"0", cases[i].@"1");
        i += 1;
    }
}

test "parse string" {
    try expect("\"\"", "\"\"");
    try expect("\"ciao\"", "\"ciao\"");
    try expect("\"ciao mondo\"", "\"ciao mondo\"");
    try expect("\"a\\nb\"", "\"a\\nb\"");
    try expect("\"a\\\"b\"", "\"a\\\"b\"");
    try expect("\"a\\\\b\"", "\"a\\\\b\"");
    try expect("\"\\x41\"", "\"A\"");
    try expect("\"\\x00\"", "\"\\x00\"");
    try expect("\"è\"", "\"è\"");
    try expect("\"a\" \"b\"", "\"a\" \"b\"");
}

test "decode string" {
    var arena = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer arena.deinit();

    var p: Parser = .{
        .arena = arena.allocator(),
        .text = "\"a\\nb\"",
    };

    const node = (try p.next()).?;

    try std.testing.expectEqualStrings("a\nb", node.is.text);
    try std.testing.expectEqual(0, node.at);
    try std.testing.expectEqual(6, p.pos);
}