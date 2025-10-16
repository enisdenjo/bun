// Bun Library Usage Example - Zig
//
// This example demonstrates how to use Bun as a library from Zig code.
// It shows:
// 1. Initializing the Bun runtime
// 2. Evaluating JavaScript code
// 3. Keeping JavaScript in memory (simulating config/plugin system)
// 4. Creating an HTTP server (API shown, full implementation pending)
// 5. Proper cleanup

const std = @import("std");
const bun_api = @cImport({
    @cInclude("bun_api.h");
});

pub fn main() !void {
    std.debug.print("=== Bun Library Usage Example ===\n\n", .{});

    // Get Bun version
    const version = bun_api.bun_version();
    std.debug.print("Using Bun version: {s}\n\n", .{version});

    // ========================================================================
    // 1. Initialize the Bun runtime
    // ========================================================================
    std.debug.print("[1] Initializing Bun runtime...\n", .{});

    var init_error: bun_api.BunError = undefined;
    const ctx = bun_api.bun_context_init(&init_error);
    if (ctx == null) {
        std.debug.print("Failed to initialize Bun: {s}\n", .{init_error.message});
        return error.BunInitFailed;
    }
    defer bun_api.bun_context_deinit(ctx);

    std.debug.print("✓ Bun runtime initialized\n\n", .{});

    // ========================================================================
    // 2. Evaluate JavaScript code
    // ========================================================================
    std.debug.print("[2] Evaluating JavaScript code...\n", .{});

    // Simple expression
    var eval_error: bun_api.BunError = undefined;
    const result1 = bun_api.bun_eval(ctx, "2 + 2", &eval_error);
    if (result1 == null) {
        std.debug.print("Failed to eval: {s}\n", .{eval_error.message});
        return error.EvalFailed;
    }
    defer bun_api.bun_value_free(result1);

    const result1_str = bun_api.bun_value_to_string(ctx, result1, &eval_error);
    if (result1_str != null) {
        defer bun_api.bun_string_free(result1_str);
        std.debug.print("  2 + 2 = {s}\n", .{result1_str});
    }

    // More complex evaluation - array methods
    const result2 = bun_api.bun_eval(ctx, "[1, 2, 3, 4, 5].reduce((a, b) => a + b, 0)", &eval_error);
    if (result2 != null) {
        defer bun_api.bun_value_free(result2);
        const result2_str = bun_api.bun_value_to_string(ctx, result2, &eval_error);
        if (result2_str != null) {
            defer bun_api.bun_string_free(result2_str);
            std.debug.print("  Array sum = {s}\n", .{result2_str});
        }
    }

    std.debug.print("✓ JavaScript evaluation working\n\n", .{});

    // ========================================================================
    // 3. Keeping JavaScript code in memory (config/plugin system)
    // ========================================================================
    std.debug.print("[3] Loading configuration via JavaScript...\n", .{});

    // Simulate loading a configuration object
    const config_code =
        \\const config = {
        \\  port: 3000,
        \\  hostname: "localhost",
        \\  routes: {
        \\    "/api": "API Handler",
        \\    "/health": "Health Check"
        \\  }
        \\};
        \\JSON.stringify(config);
    ;

    const config_result = bun_api.bun_eval(ctx, config_code, &eval_error);
    if (config_result != null) {
        defer bun_api.bun_value_free(config_result);
        const config_str = bun_api.bun_value_to_string(ctx, config_result, &eval_error);
        if (config_str != null) {
            defer bun_api.bun_string_free(config_str);
            std.debug.print("  Loaded config: {s}\n", .{config_str});
        }
    }

    // Simulate defining a request handler in JavaScript
    const handler_code =
        \\function handleRequest(req) {
        \\  return `Handled ${req.method} ${req.path}`;
        \\}
        \\handleRequest({ method: "GET", path: "/api/users" });
    ;

    const handler_result = bun_api.bun_eval(ctx, handler_code, &eval_error);
    if (handler_result != null) {
        defer bun_api.bun_value_free(handler_result);
        const handler_str = bun_api.bun_value_to_string(ctx, handler_result, &eval_error);
        if (handler_str != null) {
            defer bun_api.bun_string_free(handler_str);
            std.debug.print("  Handler result: {s}\n", .{handler_str});
        }
    }

    std.debug.print("✓ JavaScript configuration in memory\n\n", .{});

    // ========================================================================
    // 4. HTTP Server (API demonstration)
    // ========================================================================
    std.debug.print("[4] HTTP Server API (implementation pending)...\n", .{});

    // This shows the intended API usage. Full server implementation requires
    // deeper integration with Bun's internal server primitives.
    const server_config = bun_api.BunServerConfig{
        .hostname = "localhost",
        .port = 3000,
        .handler = requestHandler,
        .user_data = null,
        .ssl = .{
            .cert_path = null,
            .key_path = null,
        },
    };

    _ = server_config; // Currently unused since server is not fully implemented

    std.debug.print("  Server config prepared:\n", .{});
    std.debug.print("    - hostname: localhost\n", .{});
    std.debug.print("    - port: 3000\n", .{});
    std.debug.print("    - handler: Zig callback function\n", .{});
    std.debug.print("  [NOTE: Full server implementation requires additional work]\n\n", .{});

    // In a real implementation, you would:
    // var server_error: bun_api.BunError = undefined;
    // const server = bun_api.bun_server_start(ctx, &server_config, &server_error);
    // if (server == null) {
    //     std.debug.print("Failed to start server: {s}\n", .{server_error.message});
    //     return error.ServerFailed;
    // }
    // defer bun_api.bun_server_stop(server);
    //
    // const port = bun_api.bun_server_get_port(server);
    // std.debug.print("Server listening on http://localhost:{d}\n", .{port});
    //
    // // Run the event loop
    // _ = bun_api.bun_run(ctx);

    // ========================================================================
    // 5. Event Loop API
    // ========================================================================
    std.debug.print("[5] Event loop API...\n", .{});

    // Tick the event loop once
    const tick_result = bun_api.bun_tick(ctx);
    if (tick_result == bun_api.BUN_OK) {
        std.debug.print("  ✓ Event loop tick successful\n", .{});
    }

    std.debug.print("  [Event loop can process async operations]\n\n", .{});

    // ========================================================================
    // Cleanup happens automatically via defer
    // ========================================================================
    std.debug.print("[6] Cleanup...\n", .{});
    std.debug.print("  ✓ Resources will be freed via defer\n\n", .{});

    std.debug.print("=== Example Complete ===\n", .{});
    std.debug.print("\nThis example demonstrates the Bun library API.\n", .{});
    std.debug.print("The HTTP server implementation is planned for future work.\n", .{});
}

// HTTP request handler callback
// This would be called by the Bun server for each incoming request
fn requestHandler(request: ?*bun_api.BunRequest, user_data: ?*anyopaque) callconv(.C) ?*bun_api.BunResponse {
    _ = user_data;

    if (request) |req| {
        // Get request info
        const method = bun_api.bun_request_get_method(req);
        const path = bun_api.bun_request_get_path(req);

        std.debug.print("Handling request: {s} {s}\n", .{ method, path });

        // Create a response
        const response = bun_api.bun_response_new(200);
        if (response) |resp| {
            bun_api.bun_response_set_header(resp, "Content-Type", "text/plain");
            bun_api.bun_response_set_body(resp, "Hello from Zig + Bun!");
            return resp;
        }
    }

    // Return null to send a 500 error
    return null;
}
