//
// face_camera.cpp — 选中后整模转动，零件法线指向相机
//

#include "face_camera.h"

#include "arcball_mobile.h"
#include "explode.h"
#include "model.h"

#include <algorithm>
#include <cmath>

#include <glm/gtc/quaternion.hpp>

namespace {

constexpr float kPi = 3.14159265f;

glm::quat rotationBetween(glm::vec3 from, glm::vec3 to) {
  const float fl = glm::length(from);
  const float tl = glm::length(to);
  if (fl < 1e-6f || tl < 1e-6f) return glm::quat(1.0f, 0.0f, 0.0f, 0.0f);
  from /= fl;
  to /= tl;
  const float d = std::clamp(glm::dot(from, to), -1.0f, 1.0f);
  if (d > 0.99995f) return glm::quat(1.0f, 0.0f, 0.0f, 0.0f);
  if (d < -0.99995f) {
    glm::vec3 axis = glm::cross(glm::vec3(1.0f, 0.0f, 0.0f), from);
    if (glm::dot(axis, axis) < 1e-6f) {
      axis = glm::cross(glm::vec3(0.0f, 1.0f, 0.0f), from);
    }
    return glm::angleAxis(kPi, glm::normalize(axis));
  }
  const glm::vec3 axis = glm::cross(from, to);
  return glm::normalize(glm::quat(1.0f + d, axis.x, axis.y, axis.z));
}

glm::quat alignShortest(glm::quat from, glm::quat to) {
  if (glm::dot(from, to) < 0.0f) to = -to;
  return to;
}

/** 迭代：整模旋转后，零件法线指向相机（零件中心也会跟着转） */
glm::quat facingOrientation(glm::quat orientation, const glm::vec3& centerPre,
                            const glm::vec3& normalPre, const glm::vec3& cameraPos) {
  glm::quat q = orientation;
  for (int i = 0; i < 5; ++i) {
    const glm::vec3 worldCenter = q * centerPre;
    glm::vec3 toCam = cameraPos - worldCenter;
    if (glm::length(toCam) < 1e-5f) break;
    toCam = glm::normalize(toCam);
    const glm::vec3 worldNormal = glm::normalize(q * normalPre);
    if (glm::dot(worldNormal, toCam) > 0.99995f) break;
    q = glm::normalize(rotationBetween(worldNormal, toCam) * q);
  }
  return q;
}

}  // namespace

void FaceCamera::prepare(const Model& model) {
  clear();
  if (!model.loaded()) return;

  const auto& meshes = model.meshes;
  parts_.resize(meshes.size());

  glm::vec3 modelMin(1e9f), modelMax(-1e9f);
  bool any = false;
  std::vector<glm::vec3> normalSum(meshes.size(), glm::vec3(0.0f));

  for (size_t i = 0; i < meshes.size(); ++i) {
    glm::vec3 bmin(1e9f), bmax(-1e9f);
    bool partAny = false;
    for (const auto& v : meshes[i].vertices) {
      bmin = glm::min(bmin, v.Position);
      bmax = glm::max(bmax, v.Position);
      normalSum[i] += v.Normal;
      modelMin = glm::min(modelMin, v.Position);
      modelMax = glm::max(modelMax, v.Position);
      partAny = true;
      any = true;
    }
    if (!partAny) continue;
    parts_[i].center = 0.5f * (bmin + bmax);
    parts_[i].valid = true;
  }
  if (!any) {
    clear();
    return;
  }

  const glm::vec3 modelCenter = 0.5f * (modelMin + modelMax);
  for (size_t i = 0; i < meshes.size(); ++i) {
    Part& p = parts_[i];
    if (!p.valid) continue;
    glm::vec3 facing = normalSum[i];
    const glm::vec3 outward = p.center - modelCenter;
    if (glm::length(facing) < 1e-4f) {
      facing = (glm::length(outward) > 1e-5f) ? outward : glm::vec3(0.0f, 0.0f, 1.0f);
    }
    facing = glm::normalize(facing);
    if (glm::length(outward) > 1e-5f && glm::dot(facing, outward) < 0.0f) {
      facing = -facing;
    }
    p.facing = facing;
  }
}

bool FaceCamera::tick(float dt, ArcballMobile& arcball, const glm::mat4& preModel,
                      const glm::vec3& cameraPos, int selected, const Explode* explode) {
  bool started = false;
  if (selected != lastSelected_) {
    lastSelected_ = selected;
    animating_ = enabled_ && selected >= 0 && selected < static_cast<int>(parts_.size()) &&
                 parts_[selected].valid;
    started = animating_;
  }
  if (!enabled_ || !animating_ || parts_.empty()) return started;
  if (selected < 0 || selected >= static_cast<int>(parts_.size()) || !parts_[selected].valid) {
    animating_ = false;
    return started;
  }

  const Part& p = parts_[selected];
  glm::vec3 localCenter = p.center;
  if (explode && explode->prepared()) {
    localCenter += explode->offset(selected);
  }
  const glm::vec3 centerPre = glm::vec3(preModel * glm::vec4(localCenter, 1.0f));
  const glm::vec3 normalPre = glm::mat3(preModel) * p.facing;
  if (glm::length(normalPre) < 1e-6f) {
    animating_ = false;
    return started;
  }

  const glm::quat target =
      facingOrientation(arcball.Orientation, centerPre, glm::normalize(normalPre), cameraPos);
  glm::quat current = arcball.Orientation;
  const glm::quat aligned = alignShortest(current, target);
  if (glm::dot(current, aligned) > 0.99995f) {
    arcball.Orientation = aligned;
    animating_ = false;
    return started;
  }

  const float follow = 1.0f - std::exp(-std::max(dt, 0.0f) / 0.16f);
  arcball.Orientation = glm::normalize(glm::slerp(current, aligned, follow));
  return started;
}
