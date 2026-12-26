//
// part_isolate.h — 选中后其余零件透明，选中件标黄（类似 Tesla 查看）
//
// 开启且有选中 mesh 时生效；关闭或取消选中后恢复普通绘制。
// Render 先画透明件（关深度写），再画选中件。
//

#ifndef CORE_GL_INTERACTION_PART_ISOLATE_H_
#define CORE_GL_INTERACTION_PART_ISOLATE_H_

class PartIsolate {
 public:
  static constexpr float kGhostAlpha = 0.16f;

  bool enabled() const { return enabled_; }
  void setEnabled(bool enabled) { enabled_ = enabled; }

  bool meshOnlyEnabled() const { return meshOnlyEnabled_; }
  void setMeshOnlyEnabled(bool enabled) { meshOnlyEnabled_ = enabled; }

  /** 功能开启且当前有选中零件 */
  bool active(int selected) const { return enabled_ && selected >= 0; }

  /** 网格模式开启且当前有选中网格。 */
  bool meshOnlyActive(int selected) const { return meshOnlyEnabled_ && selected >= 0; }

  /** 该 mesh 的不透明度：未激活或选中件为 1，其余为幽灵透明 */
  float alpha(int meshIndex, int selected) const {
    if (!active(selected) || meshIndex == selected) return 1.0f;
    return kGhostAlpha;
  }

  /** 选中件是否用黄色标出 */
  bool yellow(int meshIndex, int selected) const {
    return active(selected) && meshIndex == selected;
  }

 private:
  bool enabled_ = false;
  bool meshOnlyEnabled_ = false;
};

#endif /* CORE_GL_INTERACTION_PART_ISOLATE_H_ */
