// immersive_showers_voice.asi - a VISE plugin: has the game say one of Lucia's own recorded lines.
// better_shower.luau decides which line and when ("immersive_showers.say"); a script cannot make this call itself.
// The request is the one Immersive OStim 0.8.0 uses (voice_lines.h). Nothing of the game is in this file.
#include "vise.h"
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <initializer_list>

#ifdef _WIN32
#define EXPORT extern "C" __declspec(dllexport)
#define GAME_CALL __attribute__((ms_abi))
#else
#define EXPORT extern "C"
#define GAME_CALL __attribute__((ms_abi))
#endif

static const vise_host_api_v1* g_host;
static vise_handle_t g_sub;
static uintptr_t g_base;
static bool g_off;   // another game version, or a call that never came back
alignas(16) static uint8_t g_req[0x1E0];

static vise_str_view_t view(const char* s) { return {s, std::strlen(s)}; }
static void log_line(vise_log_level_t level, const char* text) { g_host->log(g_host->ctx, level, view(text)); }

// 1.0.2.1; every start is compared before any of them is called.
struct Fn { uint32_t rva; uint8_t first[8]; };
static constexpr Fn kPed    {0x0526E340u, {0x56, 0x48, 0x83, 0xEC, 0x20, 0xE8, 0x86, 0x8F}};  // script handle -> the game's ped
static constexpr Fn kInit   {0x007D1E30u, {0x56, 0x57, 0x48, 0x83, 0xEC, 0x38, 0xC5, 0xF8}};
static constexpr Fn kParams {0x02A9E610u, {0x56, 0x57, 0x48, 0x83, 0xEC, 0x28, 0x85, 0xD2}};
static constexpr Fn kSubmit {0x01799750u, {0x56, 0x48, 0x83, 0xEC, 0x20, 0x48, 0x89, 0xD6}};
static constexpr Fn kStrFree{0x003C9020u, {0x56, 0x48, 0x83, 0xEC, 0x20, 0x80, 0x79, 0x0F}};
static constexpr Fn kHas    {0x025AC930u, {0x56, 0x57, 0x48, 0x83, 0xEC, 0x78, 0x48, 0x8D}};
static constexpr uint32_t kFree = 0x04D9C130u;    // a bare jump, nothing to compare
static constexpr uint32_t kForce = 0xF85DD899u;   // the game's own "say it anyway" parameters
static constexpr uint32_t kLucia = 0x2FE5AF54u;   // her voice
static constexpr uint64_t kPlayerPed = 0x6471F11FF69D8A77ull;  // PLAYER::PLAYER_PED_ID

template <class T> static T at(uint32_t rva) { return reinterpret_cast<T>(g_base + rva); }

static bool find_game() {
    if (g_base) return true;
    vise_target_image_info_v1 t{};
    t.size = sizeof t;
    if (g_host->target_image(g_host->ctx, &t) != VISE_OK || !t.base_address) return false;
    for (const Fn* f : {&kPed, &kInit, &kParams, &kSubmit, &kStrFree, &kHas}) {
        if (f->rva + 8ull > t.image_size || kFree + 8ull > t.image_size ||
            std::memcmp(reinterpret_cast<const void*>(t.base_address + f->rva), f->first, 8) != 0) {
            char m[96];
            std::snprintf(m, sizeof m, "immersive showers voice: %08X looks different in this game version, off", f->rva);
            log_line(VISE_LOG_WARN, m);
            g_off = true;
            return false;
        }
    }
    g_base = static_cast<uintptr_t>(t.base_address);
    return true;
}

static uintptr_t player() {
    vise_native_ctx_v1 c{};
    c.size = sizeof c;
    if (g_host->invoke_native(g_host->ctx, kPlayerPed, &c) != VISE_OK || !c.returns[0]) return 0;
    alignas(16) uint64_t handle[2] = {c.returns[0], c.returns[1]};
    return at<uintptr_t (GAME_CALL*)(const uint64_t*)>(kPed.rva)(handle);
}

// "asked", or why not.
static const char* say(uint32_t context, uint32_t take) {
    if (g_off || !find_game()) return "off";
    g_off = true;  // stays so when a call below never comes back (VISE catches the fault)
    const char* r = "asked";
    const uintptr_t ped = player();
    if (!ped) r = "no player";
    else if (!at<uint8_t (GAME_CALL*)(uint32_t, uint32_t, uint32_t)>(kHas.rva)(kLucia, context, take)) r = "no recording";
    else {
        std::memset(g_req, 0, sizeof g_req);
        at<void (GAME_CALL*)(void*)>(kInit.rva)(g_req);
        at<void (GAME_CALL*)(void*, uint32_t)>(kParams.rva)(g_req, kForce);
        std::memcpy(g_req + 0x118, &kLucia, 4);  // by name: the player has no voice set
        std::memcpy(g_req + 0x130, &context, 4);
        std::memcpy(g_req + 0x154, &take, 4);
        at<uint64_t (GAME_CALL*)(uintptr_t, void*)>(kSubmit.rva)(ped, g_req);
        at<void (GAME_CALL*)(void*)>(kStrFree.rva)(g_req + 0x120);
        uint64_t list; uint16_t n;
        std::memcpy(&list, g_req + 0xD8, 8);
        std::memcpy(&n, g_req + 0xE2, 2);
        if (n && list > 0x10000ull) at<void (GAME_CALL*)(uint64_t)>(kFree)(list);
    }
    g_off = false;
    return r;
}

// {"line":"B11C8A99:1"}: context and take. Always on the game's script thread.
static void VISE_CALL on_say(void*, vise_str_view_t, vise_str_view_t payload) {
    char j[128]{};
    if (!payload.data || payload.len >= sizeof j) return;
    std::memcpy(j, payload.data, payload.len);
    const char* p = std::strstr(j, "\"line\"");
    unsigned context = 0, take = 0;
    if (!p || std::sscanf(p + 6, " : \"%8x:%u\"", &context, &take) != 2 || !context || !take) return;
    char answer[96];
    std::snprintf(answer, sizeof answer, "{\"line\":\"%08X:%u\",\"result\":\"%s\"}", context, take, say(context, take));
    g_host->emit_event(g_host->ctx, view("immersive_showers.said"), view(answer), VISE_EVENT_EMIT_DEFERRED);
}

EXPORT vise_status_t VISE_CALL vise_plugin_init(const vise_host_api_v1* host, vise_plugin_info_v1* info) {
    if (!host || !info) return VISE_ERR_INVALID_ARG;
    if (host->abi_major != 1 || host->abi_minor < 3) return VISE_ERR_ABI_MISMATCH;
    if (g_host) return VISE_ERR_ALREADY_REGISTERED;
    info->size = sizeof *info; info->abi_major = 1; info->abi_minor = 3;
    info->name = view("immersive_showers_voice"); info->version = view("0.5.0"); info->author = view("M. Roshi");
    g_host = host;
    const vise_status_t s = host->subscribe_event(host->ctx, view("immersive_showers.say"), on_say, nullptr, &g_sub);
    if (s != VISE_OK) { g_host = nullptr; return s; }
    log_line(VISE_LOG_INFO, "immersive showers voice 0.5.0: started");
    return VISE_OK;
}

EXPORT void VISE_CALL vise_plugin_shutdown(const vise_host_api_v1* host) {
    if (!g_host || host != g_host) return;
    if (vise_handle_valid(g_sub)) host->unsubscribe_event(host->ctx, g_sub);
    g_host = nullptr; g_base = 0; g_off = false;
}
