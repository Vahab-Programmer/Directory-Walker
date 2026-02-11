const std = @import("std");
const print = std.debug.print;
fn extension(filename: []const u8,allocator:std.mem.Allocator) ![]const u8 {
    if (std.mem.lastIndexOfScalar(u8, filename, '.')) |last_dot| {
        return try allocator.dupe(u8,filename[last_dot..]);
    }
    return "";
}
pub fn main() !void {
    var gpa=std.heap.GeneralPurposeAllocator(.{}){};
    const allocator=gpa.allocator();
    defer {
        if (gpa.deinit() == .leak){
            @panic("Memory Leak Detected!");
        }
    }
    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);
    const target_dir = if (args.len > 1) args[1] else ".";
    print("Walking directory: '{s}'\n", .{target_dir});
    var dir = try std.fs.openDirAbsolute(target_dir, .{ .iterate = true });
    defer dir.close();
    var walker = try dir.walk(allocator);
    defer walker.deinit();
    var map=std.StringHashMap(usize).init(allocator);
    defer map.deinit();
    var list = std.array_list.Managed([]const u8).init(allocator);
    defer list.deinit();
    var files:usize=0;
    var dirs:usize=0;
    const start=try std.time.Instant.now();
    if (args.len>2) {
        while (try walker.next()) |entry| {
            if(entry.kind == .directory){
                dirs+=1;
                print("Walking Into: {s}\n",.{entry.path});
            }
            if (entry.kind == .file){
                var ext=try extension(std.fs.path.basename(entry.path),allocator);
                if (std.mem.eql(u8,ext,"")) ext="Unknown";
                const tmp=try map.getOrPut(ext);
                if (!tmp.found_existing){
                    try list.append(ext);
                    tmp.value_ptr.*=0;
                }
                tmp.value_ptr.*+=1;
            }
        }
    } else {
        while (try walker.next()) |entry| {
            if(entry.kind == .directory){
                dirs+=1;
            }
            if(entry.kind == .file){
                var ext=try extension(std.fs.path.basename(entry.path),allocator);
                if (std.mem.eql(u8,ext,"")) ext="Unknown";
                const tmp=try map.getOrPut(ext);
                if (!tmp.found_existing){
                    try list.append(ext);
                    tmp.value_ptr.*=0;
                }
                tmp.value_ptr.*+=1;
            }
        }
    }
    const end=try std.time.Instant.now();
    const diff=end.since(start);
    const sec=diff/std.time.ns_per_s;
    print("\nFile Type Counts:\n",.{});
    for (list.items) |key|{
        files+=map.get(key).?;
        print("<{s} : {d}> ",.{key,map.get(key).?});
    }
    print("\nFile Count: {d}\nDir Count: {d}\n",.{files,dirs});
    print("Walking Took ~{d} Seconds\n",.{sec});
    print("Walk completed!\n", .{});
}