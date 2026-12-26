//
// gl_viewer.cpp — C ABI 编排
//
//   Model          — load 顶点/动画 → Mesh + Animation
//   RendererData   — 纯场景数据袋
//   ViewportInput  — 手势改 Data 字段
//   Animator       — 播放（本句柄持有）
//   Render         — 整帧 Draw
//

#include "core/gl_viewer.h"

#include "animator.h"
#include "ray.h"
#include "render.h"
#include "renderer_data.h"
#include "viewport_input.h"

#include <memory>
#include <string>
#include <algorithm>
#include <iomanip>
#include <limits>
#include <sstream>

#include <glm/gtc/matrix_inverse.hpp>

#if defined(__ANDROID__)
#include <android/log.h>
#define CORE_GL_LOG(...) __android_log_print(ANDROID_LOG_ERROR, "core_gl", __VA_ARGS__)
#else
#define CORE_GL_LOG(...)
#endif

struct CoreGlViewer {
  RendererData data;
  std::unique_ptr<Animator> animator;
};

static void resetAnimator(CoreGlViewer* viewer) {
  viewer->animator.reset();
  if (viewer->data.model.getAnimationCount() <= 0) return;
  viewer->animator = std::make_unique<Animator>(viewer->data.model.getAnimation(0));
  // 车辆：停在绑定姿势（避免门盖循环开合导致轮子/车身错位观感）；人模/狼：自动循环
  if (viewer->data.model.isVehicleAsset()) {
    viewer->animator->setLooping(false);
    viewer->animator->setPlaying(false);
  } else {
    viewer->animator->setLooping(true);
    viewer->animator->setPlaying(true);
  }
}

extern "C" CoreGlViewer* core_gl_viewer_create(void) {
  auto* v = new CoreGlViewer();
  if (!v->data.init()) {
    CORE_GL_LOG("gl_viewer_create: init failed");
    delete v;
    return nullptr;
  }
  CORE_GL_LOG("gl_viewer_create: ok");
  return v;
}

extern "C" void core_gl_viewer_destroy(CoreGlViewer* viewer) {
  if (!viewer) return;
  viewer->animator.reset();
  viewer->data.destroy();
  delete viewer;
}

extern "C" int core_gl_viewer_load(CoreGlViewer* viewer, const char* path) {
  if (!viewer || !path) return -1;
  const bool ok = viewer->data.model.loadModel(path);
  if (ok) {
    ViewportInput::onModelLoaded(viewer->data);
    resetAnimator(viewer);
  }
  CORE_GL_LOG("gl_viewer_load: path=%s ok=%d hasModel=%d anims=%d", path, ok ? 1 : 0,
              viewer->data.hasModel() ? 1 : 0, viewer->data.model.getAnimationCount());
  return ok ? 0 : -1;
}

extern "C" int core_gl_viewer_load_memory(CoreGlViewer* viewer, const void* data, int size,
                                          const char* hint) {
  if (!viewer || !data || size <= 0) return -1;
  const bool ok =
      viewer->data.model.loadModelFromMemory(data, static_cast<size_t>(size),
                                             hint ? hint : ".obj");
  if (ok) {
    ViewportInput::onModelLoaded(viewer->data);
    resetAnimator(viewer);
  }
  return ok ? 0 : -1;
}

extern "C" void core_gl_viewer_resize(CoreGlViewer* viewer, int width, int height) {
  if (!viewer) return;
  ViewportInput::resize(viewer->data, width, height);
}

extern "C" void core_gl_viewer_orbit(CoreGlViewer* viewer, float dx, float dy) {
  if (!viewer) return;
  ViewportInput::orbit(viewer->data, dx, dy);
}

extern "C" void core_gl_viewer_orbit_end(CoreGlViewer* viewer) {
  if (!viewer) return;
  ViewportInput::orbitEnd(viewer->data);
}

extern "C" void core_gl_viewer_set_orbit_feel(CoreGlViewer* viewer, float sensitivity,
                                              float brakeFactor) {
  if (!viewer) return;
  ViewportInput::setOrbitFeel(viewer->data, sensitivity, brakeFactor);
}

extern "C" void core_gl_viewer_zoom(CoreGlViewer* viewer, float scale) {
  if (!viewer) return;
  ViewportInput::pinch(viewer->data, scale);
}

extern "C" void core_gl_viewer_dolly(CoreGlViewer* viewer, float amount) {
  if (!viewer) return;
  ViewportInput::dolly(viewer->data, amount);
}

extern "C" void core_gl_viewer_light_move_x(CoreGlViewer* viewer, float amount) {
  if (!viewer) return;
  ViewportInput::lightMoveX(viewer->data, amount);
}

extern "C" void core_gl_viewer_light_move_z(CoreGlViewer* viewer, float amount) {
  if (!viewer) return;
  ViewportInput::lightMoveZ(viewer->data, amount);
}

extern "C" void core_gl_viewer_light_drag(CoreGlViewer* viewer, float dx, float dy) {
  if (!viewer) return;
  ViewportInput::lightDrag(viewer->data, dx, dy);
}

extern "C" void core_gl_viewer_set_dir_light(CoreGlViewer* viewer, int enabled) {
  if (!viewer) return;
  ViewportInput::setDirLightEnabled(viewer->data, enabled != 0);
}

extern "C" void core_gl_viewer_set_dir_light_intensity(CoreGlViewer* viewer, float intensity) {
  if (!viewer) return;
  ViewportInput::setDirLightIntensity(viewer->data, intensity);
}

extern "C" void core_gl_viewer_set_spot_light(CoreGlViewer* viewer, int enabled) {
  if (!viewer) return;
  ViewportInput::setSpotLightEnabled(viewer->data, enabled != 0);
}

extern "C" void core_gl_viewer_set_spot_light_intensity(CoreGlViewer* viewer, float intensity) {
  if (!viewer) return;
  ViewportInput::setSpotLightIntensity(viewer->data, intensity);
}

extern "C" void core_gl_viewer_set_point_light(CoreGlViewer* viewer, int enabled) {
  if (!viewer) return;
  ViewportInput::setPointLightEnabled(viewer->data, enabled != 0);
}

extern "C" void core_gl_viewer_set_point_light_intensity(CoreGlViewer* viewer, float intensity) {
  if (!viewer) return;
  ViewportInput::setPointLightIntensity(viewer->data, intensity);
}

extern "C" void core_gl_viewer_set_point_light_color(CoreGlViewer* viewer, float r, float g,
                                                      float b) {
  if (!viewer) return;
  ViewportInput::setPointLightColor(viewer->data, r, g, b);
}

extern "C" void core_gl_viewer_camera_pan(CoreGlViewer* viewer, float amount) {
  if (!viewer) return;
  ViewportInput::cameraPan(viewer->data, amount);
}

extern "C" void core_gl_viewer_camera_pan_y(CoreGlViewer* viewer, float amount) {
  if (!viewer) return;
  ViewportInput::cameraPanY(viewer->data, amount);
}

extern "C" void core_gl_viewer_explode(CoreGlViewer* viewer, float factor) {
  if (!viewer) return;
  if (!viewer->data.explode.prepared()) {
    viewer->data.explode.prepare(viewer->data.model);
  }
  viewer->data.explode.explode(factor < 0.0f ? 1.0f : factor);
}

extern "C" void core_gl_viewer_set_explode_factor(CoreGlViewer* viewer, float factor) {
  if (!viewer) return;
  if (!viewer->data.explode.prepared() && viewer->data.model.loaded()) {
    viewer->data.explode.prepare(viewer->data.model);
  }
  viewer->data.explode.setFactor(factor < 0.0f ? 0.0f : factor);
}

extern "C" float core_gl_viewer_explode_factor(CoreGlViewer* viewer) {
  if (!viewer) return 1.0f;
  return viewer->data.explode.factor();
}

extern "C" void core_gl_viewer_implode(CoreGlViewer* viewer) {
  if (!viewer) return;
  viewer->data.explode.implode();
}

extern "C" int core_gl_viewer_pick(CoreGlViewer* viewer, float sx, float sy) {
  if (!viewer || !viewer->data.model.loaded()) return -1;
  if (!viewer->data.pick.prepared()) {
    viewer->data.pick.prepare(viewer->data.model);
  }
  if (!viewer->data.faceCamera.prepared()) {
    viewer->data.faceCamera.prepare(viewer->data.model);
  }
  const glm::mat4 viewProj = viewer->data.lastProj * viewer->data.lastView;
  const glm::mat4 invVP = glm::inverse(viewProj);
  const Ray ray = Ray::fromScreen(sx, sy, viewer->data.width, viewer->data.height, invVP);
  const Explode* ex =
      viewer->data.explode.prepared() ? &viewer->data.explode : nullptr;
  viewer->data.pick.select(ray, viewer->data.lastModel, ex);
  return viewer->data.pick.selected();
}

extern "C" int core_gl_viewer_selected(CoreGlViewer* viewer) {
  if (!viewer) return -1;
  return viewer->data.pick.selected();
}

extern "C" void core_gl_viewer_clear_selection(CoreGlViewer* viewer) {
  if (!viewer) return;
  viewer->data.pick.clearSelection();
}

extern "C" void core_gl_viewer_select(CoreGlViewer* viewer, int meshIndex) {
  if (!viewer) return;
  if (!viewer->data.pick.prepared() && viewer->data.model.loaded()) {
    viewer->data.pick.prepare(viewer->data.model);
  }
  if (!viewer->data.faceCamera.prepared() && viewer->data.model.loaded()) {
    viewer->data.faceCamera.prepare(viewer->data.model);
  }
  const int n = static_cast<int>(viewer->data.model.meshes.size());
  if (meshIndex < 0 || meshIndex >= n) {
    viewer->data.pick.clearSelection();
    return;
  }
  viewer->data.pick.setSelected(meshIndex);
}

extern "C" void core_gl_viewer_set_face_camera(CoreGlViewer* viewer, int enabled) {
  if (!viewer) return;
  viewer->data.faceCamera.setEnabled(enabled != 0);
  if (enabled == 0) viewer->data.faceCamera.cancel();
}

extern "C" int core_gl_viewer_face_camera_enabled(CoreGlViewer* viewer) {
  if (!viewer) return 0;
  return viewer->data.faceCamera.enabled() ? 1 : 0;
}

extern "C" void core_gl_viewer_set_part_isolate(CoreGlViewer* viewer, int enabled) {
  if (!viewer) return;
  viewer->data.partIsolate.setEnabled(enabled != 0);
}

extern "C" void core_gl_viewer_set_mesh_only(CoreGlViewer* viewer, int enabled) {
  if (!viewer) return;
  viewer->data.partIsolate.setMeshOnlyEnabled(enabled != 0);
}

extern "C" int core_gl_viewer_part_isolate_enabled(CoreGlViewer* viewer) {
  if (!viewer) return 0;
  return viewer->data.partIsolate.enabled() ? 1 : 0;
}

extern "C" int core_gl_viewer_mesh_count(CoreGlViewer* viewer) {
  if (!viewer) return 0;
  return static_cast<int>(viewer->data.model.meshes.size());
}

extern "C" const char* core_gl_viewer_mesh_name(CoreGlViewer* viewer, int index) {
  if (!viewer) return nullptr;
  const auto& meshes = viewer->data.model.meshes;
  if (index < 0 || index >= static_cast<int>(meshes.size())) return nullptr;
  const std::string& name = meshes[static_cast<size_t>(index)].name;
  return name.empty() ? nullptr : name.c_str();
}

extern "C" const char* core_gl_viewer_mesh_geometry_json(CoreGlViewer* viewer, int index,
                                                           const char* detail, int max_vertices) {
  static thread_local std::string out;
  out.clear();
  if (!viewer) return nullptr;
  const auto& meshes = viewer->data.model.meshes;
  if (index < 0 || index >= static_cast<int>(meshes.size())) return nullptr;
  const auto& mesh = meshes[static_cast<size_t>(index)];
  const std::string mode = detail ? detail : "summary";
  const bool includeVertices = mode == "sampled" || mode == "full";
  const bool full = mode == "full";
  const size_t limit = full ? mesh.vertices.size()
                            : std::min(mesh.vertices.size(), static_cast<size_t>(std::max(max_vertices, 1)));
  glm::vec3 bmin(std::numeric_limits<float>::max());
  glm::vec3 bmax(std::numeric_limits<float>::lowest());
  for (const auto& vertex : mesh.vertices) {
    bmin = glm::min(bmin, vertex.Position);
    bmax = glm::max(bmax, vertex.Position);
  }
  if (mesh.vertices.empty()) bmin = bmax = glm::vec3(0.0f);
  const auto q = [](float value) { std::ostringstream s; s << std::setprecision(7) << value; return s.str(); };
  out = "{\"mesh_id\":" + std::to_string(index) +
        ",\"name\":\"" + mesh.name + "\",\"vertex_count\":" + std::to_string(mesh.vertices.size()) +
        ",\"index_count\":" + std::to_string(mesh.indices.size()) +
        ",\"triangle_count\":" + std::to_string(mesh.indices.size() / 3) +
        ",\"bounds\":{\"min\":[" + q(bmin.x) + "," + q(bmin.y) + "," + q(bmin.z) +
        "],\"max\":[" + q(bmax.x) + "," + q(bmax.y) + "," + q(bmax.z) + "]}";
  if (includeVertices) {
    out += ",\"vertices\": [";
    for (size_t i = 0; i < limit; ++i) {
      if (i) out += ',';
      const auto& v = mesh.vertices[i];
      out += "[" + q(v.Position.x) + "," + q(v.Position.y) + "," + q(v.Position.z) + "," +
             q(v.Normal.x) + "," + q(v.Normal.y) + "," + q(v.Normal.z) + "," +
             q(v.TexCoords.x) + "," + q(v.TexCoords.y) + "]";
    }
    out += "]";
    if (full) {
      out += ",\"indices\": [";
      for (size_t i = 0; i < mesh.indices.size(); ++i) {
        if (i) out += ',';
        out += std::to_string(mesh.indices[i]);
      }
      out += "]";
    }
  }
  out += "}";
  return out.c_str();
}

extern "C" void core_gl_viewer_render(CoreGlViewer* viewer) {
  if (!viewer) return;
  const std::map<int, glm::mat4>* boneMats = nullptr;
  if (viewer->animator) {
    viewer->animator->updateAnimation(1.0f / 60.0f);
    boneMats = &viewer->animator->getFinalBoneMatrices();
  }
  Render::frame(viewer->data, boneMats);
}

extern "C" int core_gl_viewer_animation_count(CoreGlViewer* viewer) {
  if (!viewer) return 0;
  return viewer->data.model.getAnimationCount();
}

extern "C" const char* core_gl_viewer_animation_name(CoreGlViewer* viewer, int index) {
  if (!viewer) return nullptr;
  Animation* clip = viewer->data.model.getAnimation(index);
  if (!clip) return nullptr;
  const std::string& name = clip->getSourceName();
  return name.empty() ? nullptr : name.c_str();
}

extern "C" int core_gl_viewer_play_animation(CoreGlViewer* viewer, int index, int resetTime) {
  if (!viewer) return -1;
  Animation* clip = viewer->data.model.getAnimation(index);
  if (!clip) return -1;
  if (!viewer->animator) {
    viewer->animator = std::make_unique<Animator>(clip);
    viewer->animator->setLooping(true);
  } else {
    viewer->animator->playAnimation(clip, resetTime != 0);
  }
  viewer->animator->setPlaying(true);
  return 0;
}
