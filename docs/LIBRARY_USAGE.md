# Bun Library Usage Guide

This document provides comprehensive instructions for using Bun as a library in your own projects.

## Table of Contents

1. [Overview](#overview)
2. [Building the Bun Library](#building-the-bun-library)
3. [API Reference](#api-reference)
4. [Integration Guide](#integration-guide)
5. [Architecture Overview](#architecture-overview)
6. [Examples](#examples)
7. [Troubleshooting](#troubleshooting)

---

## Overview

Bun can be built as a shared library (`libbun-lib.so`, `libbun-lib.dylib`, or `bun-lib.dll`) that exposes core primitives for:

- **JavaScript Engine**: Initialize, evaluate, and manage JavaScript code
- **HTTP Server**: Create high-performance servers with Web Fetch API (planned)
- **Event Loop**: Run async operations and integrate with your application's runtime

The library provides a C-compatible API that can be used from Zig, C, C++, Rust, or any language with C FFI support.

### Design Philosophy

- **C-Compatible ABI**: Maximum compatibility across languages and platforms
- **Minimal Abstractions**: Direct access to Bun's internal primitives
- **Zero-Copy Where Possible**: Efficient memory management
- **Clear Ownership Semantics**: Explicit resource lifecycle management

---

## Building the Bun Library

### Prerequisites

- **CMake** 3.24 or later
- **Zig** 0.14.0 (automatically downloaded during build)
- **LLVM/Clang** (for C++ compilation)
- **Platform-specific tools**:
  - macOS: Xcode Command Line Tools
  - Linux: GCC/Clang, standard development packages
  - Windows: Visual Studio 2022 or later

### Build Commands

#### Debug Build (Recommended for Development)

```bash
# From Bun repository root
mkdir -p build/debug
cd build/debug
cmake ../.. -DCMAKE_BUILD_TYPE=Debug
cmake --build . --target bun-lib-debug

# Output: build/debug/libbun-lib-debug.so (or .dylib on macOS, .dll on Windows)
```

#### Release Build (Optimized)

```bash
# From Bun repository root
mkdir -p build/release
cd build/release
cmake ../.. -DCMAKE_BUILD_TYPE=Release
cmake --build . --target bun-lib

# Output: build/release/libbun-lib.so
```

### Build Options

```bash
# Disable library build (only build executable)
cmake -DBUILD_BUN_LIBRARY=OFF ../..

# Custom codegen path
cmake -DCODEGEN_PATH=/custom/path ../..

# Platform-specific options
cmake -DCMAKE_TOOLCHAIN_FILE=../../cmake/toolchains/linux-x64.cmake ../..
```

### Output Artifacts

After building, you'll find:

```
build/debug/
├── libbun-lib-debug.so        # The shared library (Linux)
├── libbun-lib-debug.dylib     # The shared library (macOS)
├── bun-lib-debug.dll          # The shared library (Windows)
├── bun-debug                  # The Bun executable (still built)
└── codegen/                   # Generated code
```

The library is built **alongside** the executable, not instead of it.

---

## API Reference

### Header File

All functions are defined in **`src/bun_api.h`**. Include this in your project:

```c
#include <bun_api.h>
```

---

### Error Handling

#### `BunErrorCode` (enum)

```c
typedef enum {
    BUN_OK = 0,
    BUN_ERROR_ALREADY_INITIALIZED,
    BUN_ERROR_NOT_INITIALIZED,
    BUN_ERROR_INVALID_ARGUMENT,
    BUN_ERROR_OUT_OF_MEMORY,
    BUN_ERROR_JS_EXCEPTION,
    BUN_ERROR_EVAL_FAILED,
    BUN_ERROR_SERVER_FAILED,
    BUN_ERROR_UNKNOWN,
} BunErrorCode;
```

#### `BunError` (struct)

```c
typedef struct {
    BunErrorCode code;
    char message[512];
} BunError;
```

Most functions accept an optional `BunError*` parameter for error reporting. Pass `NULL` if you don't need error details.

---

### Runtime Context

#### `bun_context_init`

```c
BunContext* bun_context_init(BunError* error);
```

**Description**: Initializes the Bun runtime. Must be called before any other Bun API functions.

**Returns**: Pointer to `BunContext` on success, `NULL` on failure.

**Example**:
```c
BunError error;
BunContext* ctx = bun_context_init(&error);
if (!ctx) {
    fprintf(stderr, "Failed to init: %s\n", error.message);
    return 1;
}
```

**Notes**:
- Thread-safe: Each thread should have its own context
- Internally initializes JavaScriptCore and creates a VM instance
- Context must be destroyed with `bun_context_deinit()`

#### `bun_context_deinit`

```c
void bun_context_deinit(BunContext* ctx);
```

**Description**: Destroys the runtime context and frees all associated resources.

**Parameters**:
- `ctx`: The context to destroy (can be `NULL`)

**Example**:
```c
bun_context_deinit(ctx);
```

---

### JavaScript Evaluation

#### `bun_eval`

```c
BunJSValue* bun_eval(BunContext* ctx, const char* code, BunError* error);
```

**Description**: Evaluates JavaScript code from a null-terminated string.

**Parameters**:
- `ctx`: The Bun context
- `code`: JavaScript code (null-terminated)
- `error`: Optional error output

**Returns**: `BunJSValue*` on success, `NULL` on failure.

**Example**:
```c
BunJSValue* result = bun_eval(ctx, "2 + 2", &error);
if (result) {
    char* str = bun_value_to_string(ctx, result, NULL);
    printf("Result: %s\n", str);
    bun_string_free(str);
    bun_value_free(result);
}
```

**Notes**:
- Code is evaluated in the global scope
- Returns the result of the last expression
- Supports full ES2024+ syntax
- Value must be freed with `bun_value_free()`

#### `bun_eval_file`

```c
BunJSValue* bun_eval_file(BunContext* ctx, const char* path, BunError* error);
```

**Description**: Evaluates a JavaScript file.

**Parameters**:
- `ctx`: The Bun context
- `path`: Absolute path to JS file (null-terminated)
- `error`: Optional error output

**Returns**: `BunJSValue*` on success, `NULL` on failure.

**Example**:
```c
BunJSValue* result = bun_eval_file(ctx, "/path/to/script.js", &error);
```

#### `bun_value_to_string`

```c
char* bun_value_to_string(BunContext* ctx, BunJSValue* value, BunError* error);
```

**Description**: Converts a JavaScript value to a string. The returned string must be freed with `bun_string_free()`.

**Returns**: Heap-allocated null-terminated string, or `NULL` on error.

**Example**:
```c
char* str = bun_value_to_string(ctx, value, NULL);
if (str) {
    printf("%s\n", str);
    bun_string_free(str);
}
```

#### `bun_value_free`

```c
void bun_value_free(BunJSValue* value);
```

**Description**: Frees a JavaScript value handle.

#### `bun_string_free`

```c
void bun_string_free(char* str);
```

**Description**: Frees a string returned by Bun API functions.

---

### HTTP Server

> **Note**: The HTTP server API is defined but not fully implemented. Full implementation requires deep integration with Bun's internal server primitives (see [Architecture Overview](#architecture-overview)).

#### `bun_server_start`

```c
BunServer* bun_server_start(BunContext* ctx, const BunServerConfig* config, BunError* error);
```

**Description**: Creates and starts an HTTP server.

**Parameters**:
- `ctx`: The Bun context
- `config`: Server configuration
- `error`: Optional error output

**Returns**: `BunServer*` on success, `NULL` on failure.

**Configuration Structure**:
```c
typedef struct {
    const char* hostname;        // "localhost", "0.0.0.0", NULL for all interfaces
    uint16_t port;               // Port (0 = auto-assign)
    BunRequestHandler handler;   // Request callback
    void* user_data;             // User-provided data for handler
    struct {
        const char* cert_path;   // SSL certificate path (optional)
        const char* key_path;    // SSL private key path (optional)
    } ssl;
} BunServerConfig;
```

**Request Handler Signature**:
```c
typedef BunResponse* (*BunRequestHandler)(BunRequest* request, void* user_data);
```

**Example**:
```c
BunResponse* handleRequest(BunRequest* req, void* user_data) {
    BunResponse* resp = bun_response_new(200);
    bun_response_set_header(resp, "Content-Type", "text/plain");
    bun_response_set_body(resp, "Hello World");
    return resp;
}

BunServerConfig config = {
    .hostname = "localhost",
    .port = 3000,
    .handler = handleRequest,
    .user_data = NULL,
    .ssl = { .cert_path = NULL, .key_path = NULL }
};

BunServer* server = bun_server_start(ctx, &config, &error);
```

#### `bun_server_get_port`

```c
uint16_t bun_server_get_port(BunServer* server);
```

**Description**: Gets the port the server is listening on (useful when port was set to 0).

#### `bun_server_stop`

```c
void bun_server_stop(BunServer* server);
```

**Description**: Stops the server and frees all resources.

---

### HTTP Request API

#### `bun_request_get_method`

```c
const char* bun_request_get_method(BunRequest* request);
```

**Returns**: HTTP method string ("GET", "POST", etc.). Do not free.

#### `bun_request_get_path`

```c
const char* bun_request_get_path(BunRequest* request);
```

**Returns**: URL path string ("/api/users"). Do not free.

#### `bun_request_get_header`

```c
const char* bun_request_get_header(BunRequest* request, const char* name);
```

**Returns**: Header value or `NULL` if not found. Do not free.

**Example**:
```c
const char* content_type = bun_request_get_header(req, "Content-Type");
```

#### `bun_request_get_body`

```c
const uint8_t* bun_request_get_body(BunRequest* request, size_t* len);
```

**Returns**: Pointer to body data and sets `*len` to body length. Returns `NULL` if no body.

---

### HTTP Response API

#### `bun_response_new`

```c
BunResponse* bun_response_new(uint16_t status_code);
```

**Description**: Creates a new HTTP response with the given status code.

**Example**:
```c
BunResponse* resp = bun_response_new(200);  // OK
BunResponse* resp = bun_response_new(404);  // Not Found
```

#### `bun_response_set_header`

```c
void bun_response_set_header(BunResponse* response, const char* name, const char* value);
```

**Description**: Sets a response header.

**Example**:
```c
bun_response_set_header(resp, "Content-Type", "application/json");
bun_response_set_header(resp, "X-Custom-Header", "value");
```

#### `bun_response_set_body`

```c
void bun_response_set_body(BunResponse* response, const char* body);
```

**Description**: Sets response body from a null-terminated string. The string is copied internally.

**Example**:
```c
bun_response_set_body(resp, "{\"status\":\"ok\"}");
```

#### `bun_response_set_body_bytes`

```c
void bun_response_set_body_bytes(BunResponse* response, const uint8_t* data, size_t len);
```

**Description**: Sets response body from a byte buffer. The data is copied internally.

**Example**:
```c
uint8_t data[] = {0x89, 0x50, 0x4E, 0x47, ...};  // PNG file
bun_response_set_body_bytes(resp, data, sizeof(data));
```

---

### Event Loop

#### `bun_run`

```c
BunErrorCode bun_run(BunContext* ctx);
```

**Description**: Runs the event loop until no more work is pending. This function blocks.

**Returns**: `BUN_OK` on success, error code on failure.

**Example**:
```c
// Start server, then run event loop
BunServer* server = bun_server_start(ctx, &config, NULL);
bun_run(ctx);  // Blocks until server stops
```

**Use Cases**:
- Running an HTTP server
- Waiting for async operations to complete
- Processing timers and promises

#### `bun_tick`

```c
BunErrorCode bun_tick(BunContext* ctx);
```

**Description**: Processes one batch of pending events. Does not block if no work is available.

**Returns**: `BUN_OK` on success, error code on failure.

**Example**:
```c
// Process events in your application's main loop
while (running) {
    bun_tick(ctx);
    // ... other application logic ...
}
```

**Use Cases**:
- Integrating with existing event loops
- Manual event processing
- Game engines and GUI applications

---

### Version Information

#### `bun_version`

```c
const char* bun_version(void);
```

**Description**: Returns the Bun version string.

**Returns**: Version string (e.g., "1.1.38"). Do not free.

**Example**:
```c
printf("Using Bun %s\n", bun_version());
```

---

## Integration Guide

### Linking Against the Library in Zig

See **`examples/zig-library-usage/build.zig`** for a complete example.

```zig
const exe = b.addExecutable(.{
    .name = "my-app",
    .root_source_file = b.path("main.zig"),
    .target = target,
    .optimize = optimize,
});

// Add Bun include path
exe.addIncludePath(b.path("{bun_root}/src"));

// Add library search path
exe.addLibraryPath(b.path("{bun_root}/build/debug"));

// Link against Bun library
exe.linkSystemLibrary("bun-lib-debug");
exe.linkLibC();

// Platform-specific libraries
if (target.result.os.tag == .linux) {
    exe.linkSystemLibrary("pthread");
    exe.linkSystemLibrary("dl");
    exe.linkSystemLibrary("m");
}
```

### Linking Against the Library in C/C++

#### Using pkg-config (Linux)

```bash
# Install library and header
sudo cmake --install build/debug

# Compile
gcc myapp.c $(pkg-config --cflags --libs bun) -o myapp
```

#### Manual Linking

```bash
# Compile
gcc myapp.c \
    -I/path/to/bun/src \
    -L/path/to/bun/build/debug \
    -lbun-lib-debug \
    -lpthread -ldl -lm \
    -o myapp

# Run (Linux)
LD_LIBRARY_PATH=/path/to/bun/build/debug ./myapp

# Run (macOS)
DYLD_LIBRARY_PATH=/path/to/bun/build/debug ./myapp
```

### Linking Against the Library in Rust

```toml
# Cargo.toml
[build-dependencies]
cc = "1.0"

[dependencies]
libc = "0.2"
```

```rust
// build.rs
fn main() {
    println!("cargo:rustc-link-search=/path/to/bun/build/debug");
    println!("cargo:rustc-link-lib=dylib=bun-lib-debug");
    println!("cargo:rustc-link-lib=pthread");
    println!("cargo:rustc-link-lib=dl");
}
```

```rust
// src/main.rs
use std::ffi::CString;
use std::ptr;

#[repr(C)]
struct BunContext {
    _private: [u8; 0],
}

#[link(name = "bun-lib-debug")]
extern "C" {
    fn bun_context_init(error: *mut u8) -> *mut BunContext;
    fn bun_context_deinit(ctx: *mut BunContext);
    fn bun_version() -> *const libc::c_char;
}

fn main() {
    unsafe {
        let version = std::ffi::CStr::from_ptr(bun_version());
        println!("Bun version: {:?}", version);
    }
}
```

---

## Architecture Overview

### How Bun as a Library Works

Bun's library architecture exposes three main layers:

```
┌─────────────────────────────────────────────┐
│          Your Application (Zig/C/Rust)     │
│                                             │
│  • Initialization                           │
│  • JavaScript evaluation                    │
│  • HTTP server creation                     │
│  • Event loop integration                   │
└─────────────────────────────────────────────┘
                    ↓
        C-Compatible API (bun_api.h)
                    ↓
┌─────────────────────────────────────────────┐
│           Bun Library (Zig)                 │
│                                             │
│  bun_api.zig → VirtualMachine               │
│             → JSGlobalObject                │
│             → Server primitives (planned)   │
└─────────────────────────────────────────────┘
                    ↓
┌─────────────────────────────────────────────┐
│         Bun Internals                       │
│                                             │
│  • JavaScriptCore (WebKit)                  │
│  • µWebSockets                              │
│  • Event Loop                               │
│  • Transpiler & Module Loader               │
└─────────────────────────────────────────────┘
```

### Core Components

#### 1. JavaScript Engine

**Files**: `src/bun.js/VirtualMachine.zig`, `src/bun.js/jsc.zig`

- **VirtualMachine**: Manages JS execution context, event loop, module loader
- **JSGlobalObject**: The global object with built-in functions
- **JavaScriptCore**: WebKit's JavaScript engine (C++)

**Flow**: `bun_eval()` → Creates SourceCode → JSC evaluates → Returns JSValue

#### 2. HTTP Server (Planned)

**Files**: `src/bun.js/api/server.zig`, `src/deps/uws/`

- **µWebSockets**: Low-level networking library (C++)
- **Request/Response**: Web Fetch API wrappers around µWS primitives
- **RequestContext**: Bridge between µWS and JavaScript

**Integration Points** (for full implementation):
1. Wrap µWS App instance in BunServer
2. Bridge native callbacks to `BunRequestHandler`
3. Convert µWS Request → `BunRequest`
4. Convert `BunResponse` → µWS Response

#### 3. Event Loop

**Files**: `src/bun.js/event_loop.zig`

- **PlatformEventLoop**: µWS loop on POSIX, custom on Windows
- **Task Queues**: Pending async operations
- **Timer Management**: setTimeout/setInterval

**Integration**:
- `bun_run()` → Calls `vm.runEventLoop()`
- `bun_tick()` → Calls `vm.tick()`

---

## Examples

### Complete JavaScript Evaluation Example (Zig)

```zig
const std = @import("std");
const c = @cImport(@cInclude("bun_api.h"));

pub fn main() !void {
    var error: c.BunError = undefined;

    // Initialize
    const ctx = c.bun_context_init(&error) orelse {
        std.debug.print("Init failed: {s}\n", .{error.message});
        return error.InitFailed;
    };
    defer c.bun_context_deinit(ctx);

    // Evaluate JavaScript
    const code = "const greet = (name) => `Hello, ${name}!`; greet('World')";
    const result = c.bun_eval(ctx, code, &error) orelse {
        std.debug.print("Eval failed: {s}\n", .{error.message});
        return error.EvalFailed;
    };
    defer c.bun_value_free(result);

    // Convert to string
    const str = c.bun_value_to_string(ctx, result, &error);
    if (str != null) {
        defer c.bun_string_free(str);
        std.debug.print("Result: {s}\n", .{str});
    }
}
```

### HTTP Server Example (C - API Design)

```c
#include <bun_api.h>
#include <stdio.h>

BunResponse* handleRequest(BunRequest* req, void* user_data) {
    const char* path = bun_request_get_path(req);
    const char* method = bun_request_get_method(req);

    printf("%s %s\n", method, path);

    BunResponse* resp = bun_response_new(200);
    bun_response_set_header(resp, "Content-Type", "text/html");
    bun_response_set_body(resp, "<h1>Hello from Bun!</h1>");

    return resp;
}

int main() {
    BunError error;
    BunContext* ctx = bun_context_init(&error);

    if (!ctx) {
        fprintf(stderr, "Failed to init: %s\n", error.message);
        return 1;
    }

    BunServerConfig config = {
        .hostname = "0.0.0.0",
        .port = 3000,
        .handler = handleRequest,
        .user_data = NULL,
        .ssl = {NULL, NULL}
    };

    BunServer* server = bun_server_start(ctx, &config, &error);
    if (!server) {
        fprintf(stderr, "Failed to start: %s\n", error.message);
        bun_context_deinit(ctx);
        return 1;
    }

    printf("Server listening on http://localhost:%d\n",
           bun_server_get_port(server));

    // Run event loop
    bun_run(ctx);

    // Cleanup
    bun_server_stop(server);
    bun_context_deinit(ctx);
    return 0;
}
```

---

## Troubleshooting

### Library Not Found at Runtime

**Error**: `error while loading shared libraries: libbun-lib-debug.so: cannot open shared object file`

**Solution**:
```bash
# Linux
export LD_LIBRARY_PATH=/path/to/bun/build/debug:$LD_LIBRARY_PATH

# macOS
export DYLD_LIBRARY_PATH=/path/to/bun/build/debug:$DYLD_LIBRARY_PATH

# Or install the library system-wide
sudo cmake --install build/debug
```

### Linker Errors

**Error**: `undefined reference to bun_context_init`

**Solution**:
- Ensure you're linking against the correct library: `-lbun-lib-debug` or `-lbun-lib`
- Check library search path is correct: `-L/path/to/bun/build/debug`
- On Windows, ensure you're using the correct import library

### JavaScript Evaluation Fails

**Error**: `BUN_ERROR_JS_EXCEPTION`

**Solution**:
```c
BunError error;
BunJSValue* result = bun_eval(ctx, code, &error);
if (!result) {
    // error.message contains the JavaScript exception
    printf("JS Error: %s\n", error.message);
}
```

### Segmentation Fault

**Possible Causes**:
1. Using `BunContext` after calling `bun_context_deinit()`
2. Freeing a value twice
3. Not initializing error struct before passing to functions

**Solution**: Use valgrind or AddressSanitizer:
```bash
# Build with ASAN
cmake -DENABLE_ASAN=ON ../..

# Run with valgrind
valgrind --leak-check=full ./your-app
```

### Thread Safety Issues

Bun contexts are **not thread-safe**. Each thread must have its own context:

```c
// WRONG - sharing context across threads
BunContext* global_ctx = bun_context_init(NULL);
pthread_create(&thread1, NULL, worker, global_ctx);  // BAD!

// CORRECT - each thread creates its own context
void* worker(void* arg) {
    BunContext* ctx = bun_context_init(NULL);
    // ... use ctx ...
    bun_context_deinit(ctx);
    return NULL;
}
```

---

## Future Work

### Planned Features

1. **Complete HTTP Server Implementation**
   - Full integration with µWebSockets
   - WebSocket support
   - Static file serving
   - Streaming request/response bodies

2. **Module System**
   - Import ES modules from library API
   - CommonJS require support
   - Dynamic imports

3. **Advanced JavaScript Integration**
   - Call JavaScript functions from native code
   - Pass native data to JavaScript
   - Expose native functions to JavaScript

4. **Streaming APIs**
   - ReadableStream/WritableStream support
   - Fetch API integration
   - File system streams

5. **Better Error Handling**
   - Stack traces for JavaScript exceptions
   - Source maps support
   - Debugger integration

### Contributing

To contribute to the Bun library:

1. See existing implementation in `src/bun_api.zig` and `src/bun_api.h`
2. Look at internal primitives in `src/bun.js/`
3. Add tests to `examples/zig-library-usage/`
4. Update this documentation

---

## Additional Resources

- **Bun Documentation**: https://bun.sh/docs
- **Example Code**: `examples/zig-library-usage/`
- **Internal Architecture**: See investigation notes in this PR
- **Bun Discord**: https://bun.sh/discord

For questions or issues, please open a GitHub issue in the Bun repository.
