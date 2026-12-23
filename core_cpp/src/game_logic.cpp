#include <cstdint>
#include <cmath>
extern "C" {
    __declspec(dllexport) int32_t calculate_damage(int32_t base_damage, int32_t armor) {
        float reduction = armor * 0.06f / (1.0f + 0.06f * std::abs(armor));
        return static_cast<int32_t>(base_damage * (1.0f - reduction));
    }
    __declspec(dllexport) void init_game() {}
}