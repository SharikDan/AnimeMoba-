#include <cstdint>
extern "C" {
    __declspec(dllexport) int32_t network_connect(const char* host, int32_t port) { return 0; }
    __declspec(dllexport) void network_disconnect() {}
}