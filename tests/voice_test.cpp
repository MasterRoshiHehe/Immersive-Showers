// Runs the plugin's own code against a made-up game image: the checked first bytes are there and lead to our functions.
#include "../source/immersive_showers_voice.cpp"
#include <sys/mman.h>
#include <cassert>
#include <string>
#include <vector>
#define MS __attribute__((ms_abi))
static uint8_t* img; static constexpr size_t SIZE = 0x07000000;
static std::vector<std::string> calls; static std::string logs, said; static vise_event_fn fn; static bool has = true, there = true; static uint32_t v, c, t, force; static uintptr_t who;
MS static uintptr_t ped(const uint64_t* h) { calls.push_back("ped"); assert(h[0] == 0x11 && h[1] == 0x22); return there ? 0xABCDE0 : 0; }
MS static void init(void* r) { calls.push_back("init"); assert((uintptr_t)r % 16 == 0); for (int i = 0; i < 0x1E0; ++i) assert(((uint8_t*)r)[i] == 0); }
MS static void params(void*, uint32_t f) { calls.push_back("params"); force = f; }
MS static uint64_t submit(uintptr_t p, void* r) { calls.push_back("submit"); who = p; memcpy(&v, (char*)r + 0x118, 4); memcpy(&c, (char*)r + 0x130, 4); memcpy(&t, (char*)r + 0x154, 4);
    uint64_t l = 0x7000000; uint16_t n = 3; memcpy((char*)r + 0xD8, &l, 8); memcpy((char*)r + 0xE2, &n, 2); return 1; }
MS static void strfree(void*) { calls.push_back("strfree"); }
MS static uint8_t hasfn(uint32_t voice, uint32_t, uint32_t) { calls.push_back("has"); assert(voice == 0x2FE5AF54); return has; }
MS static void freefn(uint64_t p) { calls.push_back("free"); assert(p == 0x7000000); }
static void put(uint32_t rva, std::vector<uint8_t> head, const void* to) {  // head, undo the head's pushes, jump on
    head.insert(head.end(), {0x48, 0xB8}); for (int i = 0; i < 8; ++i) head.push_back((uint8_t)((uintptr_t)to >> (8 * i))); head.insert(head.end(), {0xFF, 0xE0}); memcpy(img + rva, head.data(), head.size()); }
int main() {
    img = (uint8_t*)mmap(nullptr, SIZE, PROT_READ | PROT_WRITE | PROT_EXEC, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
    put(kPed.rva, {0x56, 0x48, 0x83, 0xEC, 0x20, 0xE8, 0x86, 0x8F, 0x1C, 0xFB, 0x48, 0x83, 0xC4, 0x20, 0x5E}, (void*)ped); img[0x004372D0] = 0xC3;
    put(kInit.rva, {0x56, 0x57, 0x48, 0x83, 0xEC, 0x38, 0xC5, 0xF8, 0x57, 0xC0, 0x48, 0x83, 0xC4, 0x38, 0x5F, 0x5E}, (void*)init);
    put(kParams.rva, {0x56, 0x57, 0x48, 0x83, 0xEC, 0x28, 0x85, 0xD2, 0x48, 0x83, 0xC4, 0x28, 0x5F, 0x5E}, (void*)params);
    put(kSubmit.rva, {0x56, 0x48, 0x83, 0xEC, 0x20, 0x48, 0x89, 0xD6, 0x48, 0x83, 0xC4, 0x20, 0x5E}, (void*)submit);
    put(kStrFree.rva, {0x56, 0x48, 0x83, 0xEC, 0x20, 0x80, 0x79, 0x0F, 0x00, 0x48, 0x83, 0xC4, 0x20, 0x5E}, (void*)strfree);
    put(kHas.rva, {0x56, 0x57, 0x48, 0x83, 0xEC, 0x78, 0x48, 0x8D, 0x05, 0, 0, 0, 0, 0x48, 0x83, 0xC4, 0x78, 0x5F, 0x5E}, (void*)hasfn);
    put(kFree, {}, (void*)freefn);
    vise_host_api_v1 h{}; h.size = sizeof h; h.abi_major = 1; h.abi_minor = 4;
    h.log = [](void*, vise_log_level_t, vise_str_view_t s) { logs.append(s.data, s.len) += "\n"; };
    h.target_image = [](void*, vise_target_image_info_v1* i) { i->base_address = (uint64_t)img; i->image_size = SIZE; return VISE_OK; };
    h.invoke_native = [](void*, uint64_t n, vise_native_ctx_v1* x) { assert(n == 0x6471F11FF69D8A77ull && x->size == sizeof *x); x->returns[0] = 0x11; x->returns[1] = 0x22; return VISE_OK; };
    h.subscribe_event = [](void*, vise_str_view_t n, vise_event_fn f, void*, vise_handle_t*) { assert(std::string(n.data, n.len) == "immersive_showers.say"); fn = f; return VISE_OK; };
    h.unsubscribe_event = [](void*, vise_handle_t) { return VISE_OK; };
    h.emit_event = [](void*, vise_str_view_t n, vise_str_view_t p, uint32_t f) { assert(f == VISE_EVENT_EMIT_DEFERRED && std::string(n.data, n.len) == "immersive_showers.said"); said.assign(p.data, p.len); return VISE_OK; };
    vise_plugin_info_v1 info{}; assert(vise_plugin_init(&h, &info) == VISE_OK);
    auto say_ = [&](const char* j) { calls.clear(); said.clear(); fn(nullptr, view("immersive_showers.say"), view(j)); };
    say_("{\"line\":\"B11C8A99:1\"}");
    assert(said == "{\"line\":\"B11C8A99:1\",\"result\":\"asked\"}");
    assert((calls == std::vector<std::string>{"ped", "has", "init", "params", "submit", "strfree", "free"}));
    assert(v == 0x2FE5AF54 && c == 0xB11C8A99 && t == 1 && force == 0xF85DD899 && who == 0xABCDE0);
    has = false; say_("{ \"line\" : \"0BCA4A40:2\" }"); assert(said.find("no recording") != said.npos && calls.size() == 2);
    has = true; there = false; say_("{\"line\":\"0BCA4A40:2\"}"); assert(said.find("no player") != said.npos);
    there = true; for (const char* bad : {"", "{}", "{\"line\":\"\"}", "{\"line\":\"zz:1\"}", "{\"line\":\"0:1\"}", "{\"line\":\"12:0\"}"}) { say_(bad); assert(calls.empty() && said.empty()); }
    vise_plugin_shutdown(&h); img[kSubmit.rva] = 0xE9;  // another version, or a hook of another mod
    assert(vise_plugin_init(&h, &info) == VISE_OK); say_("{\"line\":\"B11C8A99:1\"}");
    assert(calls.empty() && said.find("\"off\"") != said.npos && logs.find("01799750 looks different") != logs.npos);
    puts("voice plugin: ALL CHECKS PASSED");
}
