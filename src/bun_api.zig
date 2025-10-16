// Bun Library API - Zig Implementation
//
// This file implements the C-compatible API defined in bun_api.h
// It bridges external callers to Bun's internal primitives.

const std = @import("std");
const bun = @import("bun");
const Environment = bun.Environment;
const Output = bun.Output;

// Import Bun's JavaScript runtime internals
const JSC = bun.JSC;
const VirtualMachine = JSC.VirtualMachine;
const JSGlobalObject = JSC.JSGlobalObject;
const JSValue = JSC.JSValue;
const ZigString = JSC.ZigString;

// ============================================================================
// Error Handling
// ============================================================================

pub const BunErrorCode = enum(c_int) {
    BUN_OK = 0,
    BUN_ERROR_ALREADY_INITIALIZED,
    BUN_ERROR_NOT_INITIALIZED,
    BUN_ERROR_INVALID_ARGUMENT,
    BUN_ERROR_OUT_OF_MEMORY,
    BUN_ERROR_JS_EXCEPTION,
    BUN_ERROR_EVAL_FAILED,
    BUN_ERROR_SERVER_FAILED,
    BUN_ERROR_UNKNOWN,
};

pub const BunError = extern struct {
    code: BunErrorCode,
    message: [512]u8,

    pub fn init(code: BunErrorCode, comptime fmt: []const u8, args: anytype) BunError {
        var err = BunError{
            .code = code,
            .message = [_]u8{0} ** 512,
        };
        const msg = std.fmt.bufPrint(&err.message, fmt, args) catch "Error message too long";
        @memset(err.message[msg.len..], 0);
        return err;
    }

    pub fn set(self: *BunError, code: BunErrorCode, comptime fmt: []const u8, args: anytype) void {
        self.code = code;
        const msg = std.fmt.bufPrint(&self.message, fmt, args) catch "Error message too long";
        @memset(self.message[msg.len..], 0);
    }
};

fn setError(err_ptr: ?*BunError, code: BunErrorCode, comptime fmt: []const u8, args: anytype) void {
    if (err_ptr) |err| {
        err.set(code, fmt, args);
    }
}

// ============================================================================
// Runtime Context
// ============================================================================

pub const BunContext = struct {
    allocator: std.mem.Allocator,
    vm: ?*VirtualMachine,
    initialized: bool,

    pub fn init(allocator: std.mem.Allocator) !*BunContext {
        const ctx = try allocator.create(BunContext);
        ctx.* = .{
            .allocator = allocator,
            .vm = null,
            .initialized = false,
        };
        return ctx;
    }

    pub fn deinit(self: *BunContext) void {
        if (self.vm) |vm| {
            vm.deinit();
            self.vm = null;
        }
        self.allocator.destroy(self);
    }

    fn ensureVM(self: *BunContext) !*VirtualMachine {
        if (self.vm) |vm| return vm;

        // Initialize JSC if not already done
        if (!self.initialized) {
            JSC.initialize(false);
            self.initialized = true;
        }

        // Create VM and global object
        var vm = try VirtualMachine.init(.{
            .allocator = self.allocator,
            .args = &.{},
        });

        self.vm = vm;
        return vm;
    }
};

@export fn bun_context_init(error_ptr: ?*BunError) ?*BunContext {
    const ctx = BunContext.init(bun.default_allocator) catch |err| {
        setError(error_ptr, .BUN_ERROR_OUT_OF_MEMORY, "Failed to initialize context: {s}", .{@errorName(err)});
        return null;
    };
    return ctx;
}

@export fn bun_context_deinit(ctx: ?*BunContext) void {
    if (ctx) |c| {
        c.deinit();
    }
}

// ============================================================================
// JavaScript Evaluation
// ============================================================================

pub const BunJSValue = struct {
    value: JSValue,
    vm: *VirtualMachine,

    pub fn deinit(self: *BunJSValue, allocator: std.mem.Allocator) void {
        allocator.destroy(self);
    }
};

@export fn bun_eval(ctx: ?*BunContext, code: [*:0]const u8, error_ptr: ?*BunError) ?*BunJSValue {
    const context = ctx orelse {
        setError(error_ptr, .BUN_ERROR_NOT_INITIALIZED, "Context is null", .{});
        return null;
    };

    const vm = context.ensureVM() catch |err| {
        setError(error_ptr, .BUN_ERROR_EVAL_FAILED, "Failed to initialize VM: {s}", .{@errorName(err)});
        return null;
    };

    const global = vm.global;
    const code_slice = std.mem.span(code);

    // Evaluate the code
    const result = JSC.JSValue.fromJSPropertyNameArray(global, code_slice);

    // Check for exceptions
    if (result.isError()) {
        if (error_ptr) |err| {
            const exception_str = result.toSlice(global, bun.default_allocator);
            defer exception_str.deinit();
            err.set(.BUN_ERROR_JS_EXCEPTION, "{s}", .{exception_str.slice()});
        }
        return null;
    }

    const js_value = context.allocator.create(BunJSValue) catch {
        setError(error_ptr, .BUN_ERROR_OUT_OF_MEMORY, "Failed to allocate JS value", .{});
        return null;
    };

    js_value.* = .{
        .value = result,
        .vm = vm,
    };

    return js_value;
}

@export fn bun_eval_file(ctx: ?*BunContext, path: [*:0]const u8, error_ptr: ?*BunError) ?*BunJSValue {
    const context = ctx orelse {
        setError(error_ptr, .BUN_ERROR_NOT_INITIALIZED, "Context is null", .{});
        return null;
    };

    const path_slice = std.mem.span(path);

    // Read file content
    const file_content = std.fs.cwd().readFileAlloc(
        context.allocator,
        path_slice,
        std.math.maxInt(usize),
    ) catch |err| {
        setError(error_ptr, .BUN_ERROR_EVAL_FAILED, "Failed to read file: {s}", .{@errorName(err)});
        return null;
    };
    defer context.allocator.free(file_content);

    // Evaluate the file content
    // We need to null-terminate it for bun_eval
    const null_terminated = context.allocator.dupeZ(u8, file_content) catch {
        setError(error_ptr, .BUN_ERROR_OUT_OF_MEMORY, "Failed to allocate memory", .{});
        return null;
    };
    defer context.allocator.free(null_terminated);

    return bun_eval(ctx, null_terminated.ptr, error_ptr);
}

@export fn bun_value_to_string(ctx: ?*BunContext, value: ?*BunJSValue, error_ptr: ?*BunError) ?[*:0]u8 {
    _ = ctx;
    const js_value = value orelse {
        setError(error_ptr, .BUN_ERROR_INVALID_ARGUMENT, "Value is null", .{});
        return null;
    };

    const global = js_value.vm.global;
    const str_slice = js_value.value.toSlice(global, bun.default_allocator);
    defer str_slice.deinit();

    // Duplicate and null-terminate the string
    const result = bun.default_allocator.dupeZ(u8, str_slice.slice()) catch {
        setError(error_ptr, .BUN_ERROR_OUT_OF_MEMORY, "Failed to allocate string", .{});
        return null;
    };

    return result.ptr;
}

@export fn bun_value_free(value: ?*BunJSValue) void {
    if (value) |v| {
        v.deinit(bun.default_allocator);
    }
}

@export fn bun_string_free(str: ?[*:0]u8) void {
    if (str) |s| {
        const len = std.mem.len(s);
        bun.default_allocator.free(s[0..len :0]);
    }
}

// ============================================================================
// HTTP Server
// ============================================================================

pub const BunServer = struct {
    // TODO: Implement using actual Bun server primitives
    // This is a placeholder structure
    allocator: std.mem.Allocator,
    port: u16,
    handler: BunRequestHandler,
    user_data: ?*anyopaque,
};

pub const BunRequest = struct {
    method: []const u8,
    path: []const u8,
    headers: std.StringHashMap([]const u8),
    body: ?[]const u8,
};

pub const BunResponse = struct {
    status_code: u16,
    headers: std.StringHashMap([]const u8),
    body: ?[]const u8,
    allocator: std.mem.Allocator,

    pub fn init(allocator: std.mem.Allocator, status_code: u16) !*BunResponse {
        const response = try allocator.create(BunResponse);
        response.* = .{
            .status_code = status_code,
            .headers = std.StringHashMap([]const u8).init(allocator),
            .body = null,
            .allocator = allocator,
        };
        return response;
    }

    pub fn deinit(self: *BunResponse) void {
        var it = self.headers.iterator();
        while (it.next()) |entry| {
            self.allocator.free(entry.key_ptr.*);
            self.allocator.free(entry.value_ptr.*);
        }
        self.headers.deinit();
        if (self.body) |body| {
            self.allocator.free(body);
        }
        self.allocator.destroy(self);
    }
};

pub const BunRequestHandler = *const fn (?*BunRequest, ?*anyopaque) callconv(.C) ?*BunResponse;

pub const BunServerConfig = extern struct {
    hostname: ?[*:0]const u8,
    port: u16,
    handler: BunRequestHandler,
    user_data: ?*anyopaque,
    ssl: extern struct {
        cert_path: ?[*:0]const u8,
        key_path: ?[*:0]const u8,
    },
};

@export fn bun_server_start(ctx: ?*BunContext, config: ?*const BunServerConfig, error_ptr: ?*BunError) ?*BunServer {
    const context = ctx orelse {
        setError(error_ptr, .BUN_ERROR_NOT_INITIALIZED, "Context is null", .{});
        return null;
    };

    const cfg = config orelse {
        setError(error_ptr, .BUN_ERROR_INVALID_ARGUMENT, "Config is null", .{});
        return null;
    };

    // TODO: Implement actual server using Bun's server primitives
    // This is a placeholder that shows the structure
    const server = context.allocator.create(BunServer) catch {
        setError(error_ptr, .BUN_ERROR_OUT_OF_MEMORY, "Failed to allocate server", .{});
        return null;
    };

    server.* = .{
        .allocator = context.allocator,
        .port = cfg.port,
        .handler = cfg.handler,
        .user_data = cfg.user_data,
    };

    // In a real implementation, we would:
    // 1. Create a Bun server using the primitives from server.zig
    // 2. Set up the request handler callback bridge
    // 3. Start listening on the specified port

    setError(error_ptr, .BUN_ERROR_SERVER_FAILED, "Server implementation not yet complete", .{});
    context.allocator.destroy(server);
    return null;
}

@export fn bun_server_get_port(server: ?*BunServer) u16 {
    const srv = server orelse return 0;
    return srv.port;
}

@export fn bun_server_stop(server: ?*BunServer) void {
    if (server) |srv| {
        srv.allocator.destroy(srv);
    }
}

// ============================================================================
// HTTP Request API
// ============================================================================

@export fn bun_request_get_method(request: ?*BunRequest) [*:0]const u8 {
    const req = request orelse return "";
    return req.method.ptr;
}

@export fn bun_request_get_path(request: ?*BunRequest) [*:0]const u8 {
    const req = request orelse return "";
    return req.path.ptr;
}

@export fn bun_request_get_header(request: ?*BunRequest, name: [*:0]const u8) ?[*:0]const u8 {
    const req = request orelse return null;
    const name_slice = std.mem.span(name);
    const value = req.headers.get(name_slice) orelse return null;
    return value.ptr;
}

@export fn bun_request_get_body(request: ?*BunRequest, len: ?*usize) ?[*]const u8 {
    const req = request orelse return null;
    const body = req.body orelse return null;
    if (len) |l| {
        l.* = body.len;
    }
    return body.ptr;
}

// ============================================================================
// HTTP Response API
// ============================================================================

@export fn bun_response_new(status_code: u16) ?*BunResponse {
    return BunResponse.init(bun.default_allocator, status_code) catch null;
}

@export fn bun_response_set_header(response: ?*BunResponse, name: [*:0]const u8, value: [*:0]const u8) void {
    const resp = response orelse return;
    const name_slice = std.mem.span(name);
    const value_slice = std.mem.span(value);

    const name_copy = resp.allocator.dupe(u8, name_slice) catch return;
    const value_copy = resp.allocator.dupe(u8, value_slice) catch {
        resp.allocator.free(name_copy);
        return;
    };

    resp.headers.put(name_copy, value_copy) catch {
        resp.allocator.free(name_copy);
        resp.allocator.free(value_copy);
    };
}

@export fn bun_response_set_body(response: ?*BunResponse, body: [*:0]const u8) void {
    const resp = response orelse return;
    const body_slice = std.mem.span(body);

    if (resp.body) |old_body| {
        resp.allocator.free(old_body);
    }

    resp.body = resp.allocator.dupe(u8, body_slice) catch return;
}

@export fn bun_response_set_body_bytes(response: ?*BunResponse, data: [*]const u8, len: usize) void {
    const resp = response orelse return;

    if (resp.body) |old_body| {
        resp.allocator.free(old_body);
    }

    resp.body = resp.allocator.dupe(u8, data[0..len]) catch return;
}

// ============================================================================
// Event Loop
// ============================================================================

@export fn bun_run(ctx: ?*BunContext) BunErrorCode {
    const context = ctx orelse return .BUN_ERROR_NOT_INITIALIZED;
    const vm = context.ensureVM() catch return .BUN_ERROR_UNKNOWN;

    // Run the event loop
    vm.runEventLoop();
    return .BUN_OK;
}

@export fn bun_tick(ctx: ?*BunContext) BunErrorCode {
    const context = ctx orelse return .BUN_ERROR_NOT_INITIALIZED;
    const vm = context.ensureVM() catch return .BUN_ERROR_UNKNOWN;

    // Tick the event loop once
    vm.tick();
    return .BUN_OK;
}

// ============================================================================
// Version Information
// ============================================================================

@export fn bun_version() [*:0]const u8 {
    return bun.Environment.version_string.ptr;
}
