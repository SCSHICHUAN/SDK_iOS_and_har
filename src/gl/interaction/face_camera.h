//
// face_camera.h — 选中后整模转到正对相机
//
// 「自动转动」开启且选中 mesh 时，旋转整个模型到该零件对应位置：
// 朝外法线指向相机（法线与视线平行，面与相机垂直）。
// 关闭时选中只高亮，模型不转。用户拖动会打断这次转动。
//

#ifndef CORE_GL_INTERACTION_FACE_CAMERA_H_
#define CORE_GL_INTERACTION_FACE_CAMERA_H_

#include <vector>

#include <glm/glm.hpp>
#include <glm/gtc/quaternion.hpp>

class Model;
class Explode;
class ArcballMobile;

/**
 * 选中零件时转动整个模型，让该零件正对相机。
 * prepare(Model) 缓存各零件中心与朝向；tick 改 arcball 朝向。
 */
class FaceCamera {
 public:
  bool enabled() const { return enabled_; }
  void setEnabled(bool enabled) {
    if (enabled && !enabled_) lastSelected_ = -2;
    if (!enabled) animating_ = false;
    enabled_ = enabled;
  }

  bool prepared() const { return !parts_.empty(); }
  int partCount() const { return static_cast<int>(parts_.size()); }
  bool animating() const { return animating_; }

  /** 功能：缓存各 mesh 中心与朝外法线 */
  void prepare(const Model& model);

  /**
   * 功能：选中变化时，把整模转到该零件法线指向相机。
   * 参数：preModel — arcball 之前的模型矩阵（进场旋转 / 缩放 / 移到原点）
   *       explode — 可选，零件中心随爆炸位移
   * 返回：本帧是否刚开始转动（调用方可清掉拖动惯性）
   */
  bool tick(float dt, ArcballMobile& arcball, const glm::mat4& preModel,
            const glm::vec3& cameraPos, int selected, const Explode* explode = nullptr);

  /** 用户拖动模型时打断正对转动 */
  void cancel() { animating_ = false; }

  void clear() {
    parts_.clear();
    animating_ = false;
    lastSelected_ = -1;
  }

 private:
  struct Part {
    glm::vec3 center{0.0f};
    glm::vec3 facing{0.0f, 0.0f, 1.0f};
    bool valid = false;
  };

  bool enabled_ = false;
  bool animating_ = false;
  int lastSelected_ = -1;
  std::vector<Part> parts_;
};

#endif /* CORE_GL_INTERACTION_FACE_CAMERA_H_ */
