# Bun Library Usage Example (Zig)

This example demonstrates how to use Bun as a library from Zig code.

## What This Example Shows

1. **Runtime Initialization**: How to initialize and tear down the Bun runtime
2. **JavaScript Evaluation**: Evaluating JS code from strings
3. **Persistent JS Context**: Keeping JavaScript objects in memory (useful for configs/plugins)
4. **HTTP Server API**: The intended API for creating servers (implementation pending)
5. **Event Loop Integration**: How to interact with Bun's async runtime
6. **Proper Resource Management**: Using Zig's `defer` for cleanup

## Prerequisites

1. Build the Bun library from the repository root:
   ```bash
   cd ../..  # Go to Bun repository root
   bun run build:debug  # or build:release
   ```

2. Ensure Zig is installed (version 0.14.0 or compatible)

## Building and Running

```bash
# Build the example
zig build

# Run the example
zig build run
```

### Custom Bun Root Path

If you built Bun in a different location:

```bash
zig build run -Dbun-root=/path/to/bun/repo
```

## Expected Output

```
=== Bun Library Usage Example ===

Using Bun version: 1.x.x

[1] Initializing Bun runtime...
✓ Bun runtime initialized

[2] Evaluating JavaScript code...
  2 + 2 = 4
  Array sum = 15
✓ JavaScript evaluation working

[3] Loading configuration via JavaScript...
  Loaded config: {"port":3000,"hostname":"localhost",...}
  Handler result: Handled GET /api/users
✓ JavaScript configuration in memory

[4] HTTP Server API (implementation pending)...
  Server config prepared:
    - hostname: localhost
    - port: 3000
    - handler: Zig callback function
  [NOTE: Full server implementation requires additional work]

[5] Event loop API...
  ✓ Event loop tick successful
  [Event loop can process async operations]

[6] Cleanup...
  ✓ Resources will be freed via defer

=== Example Complete ===

This example demonstrates the Bun library API.
The HTTP server implementation is planned for future work.
```

## Code Structure

- **main.zig**: The example code demonstrating all Bun library features
- **build.zig**: Zig build configuration showing how to link against Bun
- **README.md**: This file

## Next Steps

To integrate Bun into your own Zig project:

1. Build the Bun library
2. Add the include path: `{bun_root}/src`
3. Link against `libbun-lib-debug.so` or `libbun-lib.so`
4. Follow the patterns shown in `main.zig`

For complete documentation, see `../../docs/LIBRARY_USAGE.md`
