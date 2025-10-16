/*
 * Bun Library API - C Header
 *
 * This file provides a C-compatible API for using Bun as a library.
 * It exposes core primitives including:
 * - JavaScript engine initialization and evaluation
 * - HTTP server creation with Web Fetch API
 * - Event loop and async runtime management
 */

#ifndef BUN_API_H
#define BUN_API_H

#include <stddef.h>
#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

// ============================================================================
// Error Handling
// ============================================================================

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

typedef struct {
    BunErrorCode code;
    char message[512];
} BunError;

// ============================================================================
// Runtime Context
// ============================================================================

// Opaque handle to a Bun runtime context
typedef struct BunContext BunContext;

/**
 * Initialize the Bun runtime.
 * Must be called before any other Bun API functions.
 *
 * @param error Output parameter for error information (can be NULL)
 * @return Pointer to BunContext on success, NULL on failure
 */
BunContext* bun_context_init(BunError* error);

/**
 * Destroy the Bun runtime context and free all associated resources.
 *
 * @param ctx The context to destroy
 */
void bun_context_deinit(BunContext* ctx);

// ============================================================================
// JavaScript Evaluation
// ============================================================================

// Opaque handle to a JavaScript value
typedef struct BunJSValue BunJSValue;

/**
 * Evaluate JavaScript code from a string.
 *
 * @param ctx The Bun context
 * @param code The JavaScript code to evaluate (null-terminated)
 * @param error Output parameter for error information (can be NULL)
 * @return Pointer to BunJSValue on success, NULL on failure
 */
BunJSValue* bun_eval(BunContext* ctx, const char* code, BunError* error);

/**
 * Evaluate a JavaScript file.
 *
 * @param ctx The Bun context
 * @param path Absolute path to the JavaScript file (null-terminated)
 * @param error Output parameter for error information (can be NULL)
 * @return Pointer to BunJSValue on success, NULL on failure
 */
BunJSValue* bun_eval_file(BunContext* ctx, const char* path, BunError* error);

/**
 * Convert a JavaScript value to a string.
 * The returned string must be freed with bun_string_free().
 *
 * @param ctx The Bun context
 * @param value The JavaScript value
 * @param error Output parameter for error information (can be NULL)
 * @return Heap-allocated string on success, NULL on failure
 */
char* bun_value_to_string(BunContext* ctx, BunJSValue* value, BunError* error);

/**
 * Free a JavaScript value handle.
 *
 * @param value The value to free
 */
void bun_value_free(BunJSValue* value);

/**
 * Free a string returned by Bun API functions.
 *
 * @param str The string to free
 */
void bun_string_free(char* str);

// ============================================================================
// HTTP Server
// ============================================================================

// Opaque handle to an HTTP server
typedef struct BunServer BunServer;

// Opaque handles for HTTP Request and Response
typedef struct BunRequest BunRequest;
typedef struct BunResponse BunResponse;

/**
 * Callback function for handling HTTP requests.
 *
 * @param request The incoming HTTP request (read-only)
 * @param user_data User-provided data passed during server creation
 * @return A response object, or NULL to send a 500 error
 */
typedef BunResponse* (*BunRequestHandler)(BunRequest* request, void* user_data);

typedef struct {
    // Hostname to bind to (e.g., "localhost", "0.0.0.0")
    // NULL or empty string means all interfaces
    const char* hostname;

    // Port to listen on (0 = auto-assign)
    uint16_t port;

    // Request handler callback
    BunRequestHandler handler;

    // User data passed to the handler
    void* user_data;

    // SSL/TLS configuration (optional)
    struct {
        const char* cert_path;  // Path to certificate file
        const char* key_path;   // Path to private key file
    } ssl;
} BunServerConfig;

/**
 * Create and start an HTTP server.
 *
 * @param ctx The Bun context
 * @param config Server configuration
 * @param error Output parameter for error information (can be NULL)
 * @return Pointer to BunServer on success, NULL on failure
 */
BunServer* bun_server_start(BunContext* ctx, const BunServerConfig* config, BunError* error);

/**
 * Get the actual port the server is listening on.
 * Useful when port was set to 0 for auto-assignment.
 *
 * @param server The server handle
 * @return The port number, or 0 if server is invalid
 */
uint16_t bun_server_get_port(BunServer* server);

/**
 * Stop the server and free all associated resources.
 *
 * @param server The server to stop
 */
void bun_server_stop(BunServer* server);

// ============================================================================
// HTTP Request API
// ============================================================================

/**
 * Get the HTTP method as a string (e.g., "GET", "POST")
 *
 * @param request The request handle
 * @return String representing the HTTP method (do not free)
 */
const char* bun_request_get_method(BunRequest* request);

/**
 * Get the request URL path (e.g., "/api/users")
 *
 * @param request The request handle
 * @return URL path string (do not free)
 */
const char* bun_request_get_path(BunRequest* request);

/**
 * Get a request header value by name.
 *
 * @param request The request handle
 * @param name Header name (case-insensitive)
 * @return Header value string, or NULL if not found (do not free)
 */
const char* bun_request_get_header(BunRequest* request, const char* name);

/**
 * Get the request body as a byte buffer.
 *
 * @param request The request handle
 * @param len Output parameter for body length
 * @return Pointer to body data (do not free), or NULL if no body
 */
const uint8_t* bun_request_get_body(BunRequest* request, size_t* len);

// ============================================================================
// HTTP Response API
// ============================================================================

/**
 * Create a new HTTP response.
 *
 * @param status_code HTTP status code (e.g., 200, 404)
 * @return Pointer to BunResponse, must be returned from request handler
 */
BunResponse* bun_response_new(uint16_t status_code);

/**
 * Set a response header.
 *
 * @param response The response handle
 * @param name Header name
 * @param value Header value
 */
void bun_response_set_header(BunResponse* response, const char* name, const char* value);

/**
 * Set the response body from a string.
 * The string will be copied internally.
 *
 * @param response The response handle
 * @param body The response body (null-terminated string)
 */
void bun_response_set_body(BunResponse* response, const char* body);

/**
 * Set the response body from a byte buffer.
 * The data will be copied internally.
 *
 * @param response The response handle
 * @param data Pointer to response data
 * @param len Length of the data in bytes
 */
void bun_response_set_body_bytes(BunResponse* response, const uint8_t* data, size_t len);

// ============================================================================
// Event Loop
// ============================================================================

/**
 * Run the event loop until no more work is pending.
 * This function blocks until all async operations complete.
 *
 * @param ctx The Bun context
 * @return BUN_OK on success, error code on failure
 */
BunErrorCode bun_run(BunContext* ctx);

/**
 * Tick the event loop once, processing one batch of pending events.
 * This function does not block if no work is pending.
 *
 * @param ctx The Bun context
 * @return BUN_OK on success, error code on failure
 */
BunErrorCode bun_tick(BunContext* ctx);

// ============================================================================
// Version Information
// ============================================================================

/**
 * Get the Bun library version string.
 *
 * @return Version string (do not free)
 */
const char* bun_version(void);

#ifdef __cplusplus
}
#endif

#endif // BUN_API_H
