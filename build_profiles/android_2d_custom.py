# Godot 4.3 SCons build profile for Cozy Farm Android (2D-only, arm64 release template)
# Audit baseline: v1.4.0 (d7cf9de) — GL Compatibility (GLES3), 0 3D nodes, 0 PointLight2D,
# 0 RegEx calls, 0 HTTP/WebSocket/ENet networking, AStarGrid2D pathfinding (core/math).

# Core target & size optimization
platform = "android"
arch = "arm64"
target = "template_release"
optimize = "size"
lto = "thin"
debug_symbols = "no"
disable_3d = "yes"
vulkan = "no"
opengl3 = "yes"
deprecated = "no"

# Disable unused 3D, VR/XR, geometry, and navigation modules
module_godot_physics_3d_enabled = "no"
module_navigation_enabled = "no"
module_openxr_enabled = "no"
module_mobile_vr_enabled = "no"
module_gltf_enabled = "no"
module_fbx_enabled = "no"
module_csg_enabled = "no"
module_gridmap_enabled = "no"
module_meshoptimizer_enabled = "no"
module_vhacd_enabled = "no"
module_xatlas_unwrap_enabled = "no"
module_raycast_enabled = "no"

# Disable unused texture, video, MP3, camera, regex, and networking modules
module_basis_universal_enabled = "no"
module_dds_enabled = "no"
module_hdr_enabled = "no"
module_tga_enabled = "no"
module_tinyexr_enabled = "no"
module_jpg_enabled = "no"
module_ktx_enabled = "no"
module_theora_enabled = "no"
module_minimp3_enabled = "no"
module_camera_enabled = "no"
module_enet_enabled = "no"
module_multiplayer_enabled = "no"
module_webrtc_enabled = "no"
module_websocket_enabled = "no"
module_upnp_enabled = "no"
module_mbedtls_enabled = "no"
module_regex_enabled = "no"  # 0 RegEx usages found across autoload/, scenes/, project.godot, tests/

# Keep required 2D runtime, font, audio, and texture modules explicitly enabled
module_gdscript_enabled = "yes"
module_godot_physics_2d_enabled = "yes"
module_freetype_enabled = "yes"
module_msdfgen_enabled = "yes"
module_ogg_enabled = "yes"
module_vorbis_enabled = "yes"
module_webp_enabled = "yes"

# Text server choice: keep TextServerAdvanced (ICU + HarfBuzz) enabled for safe
# TextServer.AUTOWRAP_WORD_SMART across 7 UI panels and Android system fallback
# rendering of non-Latin UI glyphs (♥, ★, ⚠️, ✓, ✗, •, —, 🌱, 🎁, 💧, 🟫).
# Override via CLI/workflow (`module_text_server_adv_enabled=no module_text_server_fb_enabled=yes`)
# only after on-device glyph verification if benchmarking further size reduction.
module_text_server_adv_enabled = "yes"
module_text_server_fb_enabled = "no"
